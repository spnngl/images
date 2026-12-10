# hadron

Hadron Linux (`ghcr.io/kairos-io/hadron-fips`), made a Kairos image, for
the Kubernetes nodes of Cluster API clusters (OpenStack VMs), amd64 and
arm64. Its node policy is `bootc/fedora-coreos`'. Sources and the reason
for each choice: [REFERENCES.md](REFERENCES.md).

## Rules

- **Layers**, the Containerfile's stages: `system` (kairos-init, then
  `sysroot/system/`), `image` (`sysroot/vm/`, files of one platform), then
  `goss`, `check` and `reports`, which check `image`; `image` is the
  default stage. A file goes in `vm` if only a VM uses it, else in
  `system`.
- **One image for VMs and bare metal**, told apart by
  `systemd-detect-virt`: a `vm` unit or file has
  `ConditionVirtualization=vm` (`Virtualization=vm` for a `.network`).
- **Copies of `bootc/fedora-coreos`' files** are listed in REFERENCES.md,
  "Copies": a change to one is made to the other, or its difference
  written there.
- **Kernel arguments** are files of `sysroot/system/usr/lib/hadron/kargs.d/`,
  one per concern (`<name>-x86_64.conf`, `<name>-aarch64.conf` for one
  architecture), which `kargs.sh` writes into Kairos' GRUB config.
- **`/var` is persistent, whole** (`sysroot/system/system/oem/02_hadron_layout.yaml`);
  `/etc` and `/srv` are overlays in RAM, but for Kairos' persistent
  folders below them (`/etc/ssh`, `/etc/kubernetes`, ...).
- **SSH keys** are only in `/usr/lib/ssh/authorized_keys/`: sshd reads
  no other file. Its drop-ins are `0600`, sorted before the base's.
- **Checks** go in the layer that ships what they check: the image's
  files in `test/<layer>/build.yaml` (goss, at every build), the booted
  node in `test/<layer>/node.yaml` (goss, `test.sh node`), each listed in
  `test/build.yaml` or `test/node.yaml`.

## Layout

- `disk-image.sh`: the image for one architecture, made a qcow2 disk by
  AuroraBoot; `.qcow2.xz` to upload to Glance.
- `vm.sh`, `test.sh`: a test VM on this host (QEMU, EFI), one per
  architecture, and the goss suites run on it. Files in `.work/`
  (git-ignored).

## Build check

Per architecture, `ARCH=amd64` and `ARCH=arm64`:

```sh
docker buildx bake -f docker-bake.hcl -f kairos/docker-bake.hcl -f kairos/hadron/docker-bake.hcl \
  --set hadron.platform=linux/${ARCH} --set hadron.target=reports \
  --set hadron.output=type=local,dest=kairos/hadron/.work/reports-${ARCH} hadron
cat kairos/hadron/.work/reports-${ARCH}/summary.txt
ARCH=${ARCH} kairos/hadron/vm.sh disk
ARCH=${ARCH} kairos/hadron/vm.sh check
ARCH=${ARCH} kairos/hadron/vm.sh down
```

`vm.sh check` boots the VM, runs `test.sh node`, reboots, checks that
`/var` and the machine ID outlived the reboot, then runs `test.sh node`
again.

Done when `kairos/hadron/.work/reports-${ARCH}/failed` is absent and each
command exits 0, on both architectures. The architecture the host can't
run natively is emulated (TCG): its boot takes minutes. Building amd64 on
an Apple Silicon Mac needs QEMU emulation, not Rosetta (REFERENCES.md,
"Building amd64 on Apple Silicon").
