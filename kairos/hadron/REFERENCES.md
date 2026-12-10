# hadron: references

## Sources

Read each at the version `docker-bake.hcl` pins.

- Base image: `github.com/kairos-io/hadron` at `HADRON_VERSION`
  (`Dockerfile`: the packages, the FIPS build, sshd's `02-hadron-fips.conf`;
  `examples/add-packages/`); tags:
  <https://github.com/kairos-io/hadron/pkgs/container/hadron-fips>
- Kairos: `github.com/kairos-io/kairos` at `KAIROS_VERSION`, one
  repository for every tool:
  - `kairos-init/pkg/stages/` (what `install` and `init` do),
    `kairos-init/pkg/bundled/cloudconfigs/` (the `/system/oem/` configs:
    `00_rootfs.yaml`, `01_extra_binds.yaml`, those the Containerfile
    removes), `kairos-init/pkg/bundled/ssh_hardening.go`;
  - `immucore/pkg/state/` (`steps_shared.go`: the mounts of
    `/run/cos/cos-layout.env`), `immucore/pkg/dag/dag_normal_boot.go`;
  - `auroraboot/pkg/schema/config.go` (the `disk.*` settings),
    `auroraboot/pkg/ops/rawDiskGeneration.go`, `rawDiskState.go`;
  - `agent/pkg/constants/constants.go`.
- Documentation: `github.com/kairos-io/kairos-docs`
  (`versioned_docs/version-<KAIROS_VERSION>/`: `architecture/`,
  `reference/`).
- Kernel arguments: <https://www.kernel.org/doc/html/latest/admin-guide/kernel-parameters.html>,
  `Documentation/admin-guide/LSM/` (lockdown); fedora-coreos'
  REFERENCES.md, "Kernel arguments".
- goss: `github.com/goss-org/goss` at the tag of the Containerfile's
  `goss-bin` stage and `test.sh`.

## Decisions

### Kairos

kairos-init makes Hadron a Kairos image: immucore mounts the system at
boot, kairos-agent and AuroraBoot install it. No Kairos provider (`-p`):
the clusters are Cluster API's, with kubeadm, and a provider brings its
own Kubernetes (k3s, k0s).

### Layers

As fedora-coreos': one stage per layer, `system` then `image`, so that a
change to one layer rebuilds it and those after. `system` is
kairos-init's run and every node's files; `image` is the files of one
platform. The checks are stages after `image` (`goss`, `check`,
`reports`), so the image ships no test tool.

### cloud-init

cloud-init owns the node's user data: Cluster API's kubeadm bootstrap
writes cloud-init. Kairos' `00_datasource.yaml` reads the same
datasource; one reader only, so it goes. Its other configs that act on
user data or set a user, a hostname or the network go with it
(Containerfile).

### Layout

Kairos mounts `/var` as a RAM overlay, with a list of persistent folders
below it. A kubelet, containerd and their logs write everywhere under
`/var`; a list would always miss one. `02_hadron_layout.yaml` makes `/var`
persistent, whole, as fedora-coreos' `/var`. It runs in the `rootfs`
stage after `00_rootfs.yaml` and edits the file this one writes,
`/run/cos/cos-layout.env`, under the same condition (the active system).
immucore sorts binds by depth, so `/var/log/audit`, which it always binds,
still mounts after `/var`.

`/etc` and `/srv` stay overlays in RAM, as Kairos has them; Kairos'
persistent folders below `/etc` (`/etc/ssh`, `/etc/kubernetes`,
`/etc/cni`, ...) keep what must last.

### Disk

`disk-image.sh` runs AuroraBoot in docker on the image loaded under a
local name: `disk.efi`, `disk.boot_active` (the disk boots the active
system, no installer), `disk.state_slots=1` (no passive system),
`disk.no_recovery`. Nodes are replaced, never upgraded: a passive or
recovery system would only take space. The disk is the image's size;
`COS_PERSISTENT` grows to the volume on first boot.

The output is a qcow2, or `.qcow2.xz` to upload to Glance by hand, as
fedora-coreos' releases: xz to move it, unpacked before the upload.

### Kernel arguments

Kairos builds every boot entry's command line in GRUB, from
`/etc/cos/bootargs.cfg`'s `baseCmd`. `kargs.sh` adds the image's,
`/usr/lib/hadron/kargs.d/*.conf`, after it, at build: one file per
concern, as fedora-coreos' `kargs.d`, so that an image deletes one by
name. The GPU image deletes `10-lockdown.conf` and `20-fips.conf`:
NVIDIA's modules, built for it, are unsigned.

### Copies

Files of `bootc/fedora-coreos/sysroot/`, at the same path below
`sysroot/`, for the same node policy. Each says so in its first comment.
Their comments differ where the bases do (Ignition, ostree); a change of
policy is made to both.

- `system/etc/ssh/sshd_config.d/00-hardening.conf`: no
  `GSSAPIAuthentication`, which Hadron's sshd, built without Kerberos,
  rejects; ciphers and key exchanges are Hadron's FIPS ones.
- `system/etc/ssh/sshd_config.d/90-allow-proxyjump.conf`,
  `system/etc/sudoers.d/00-defaults`, `system/etc/sudoers.d/99-rootless`,
  `system/etc/hostname`, `system/usr/lib/ssh/authorized_keys/rootless`,
  `system/usr/lib/systemd/resolved.conf.d/10-default.conf`,
  `system/usr/lib/systemd/system/systemd-networkd-wait-online.service.d/10-any.conf`.
- `system/usr/lib/sysusers.d/rootless.conf`,
  `system/usr/lib/tmpfiles.d/rootless.conf`: the home is
  `/home/rootless`, persistent here, not `/var/home`.
- `vm/usr/lib/systemd/network/99-vm-dhcp.network`.

### Test VM

`vm.sh` boots the disk under QEMU on this host, EFI, accelerated when the
host runs the architecture (HVF on macOS, KVM on Linux), emulated (TCG)
otherwise. Its disk carries a test key in a Kairos config on `COS_OEM`,
read by the initramfs: a release disk has none. The config adds an sshd
drop-in that sorts before `00-hardening.conf` and adds
`/etc/ssh/vm-test-keys/%u` to `AuthorizedKeysFile`.

### Building amd64 on Apple Silicon

Docker Desktop runs amd64 containers under Rosetta by default. Under
Rosetta, `dracut-install` fails `lstat` on `/usr/lib` (`Invalid
argument`): kairos-init's initrd lacks musl's loader, and the kernel
finds no init (`Kernel panic - not syncing: No working init found`).
QEMU's emulation builds it right. Register it, then remove the cache of a
build made under Rosetta (`docker buildx du --verbose`, `docker buildx
prune --filter id=<id>` from the last layer up), as its layers would come
back:

```sh
docker run --privileged --rm tonistiigi/binfmt --install amd64
```

The registration lasts until Docker restarts. `test/system/build.yaml`
fails a build whose initrd lacks the loader.
