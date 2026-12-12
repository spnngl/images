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
- cloud-init: `github.com/canonical/cloud-init` at `CLOUD_INIT`'s tag
  (`meson.build`, `systemd/*.tmpl`, `cloudinit/socket.py`,
  `cloudinit/distros/arch.py`, `cloudinit/config/cc_*.py`;
  `doc/rtd/reference/breaking_changes.rst`); modules:
  <https://docs.cloud-init.io/en/latest/reference/modules.html>.
- Hadron's toolchain image, `ghcr.io/kairos-io/hadron-toolchain` at
  `HADRON_VERSION`: Python and what builds cloud-init.
- CIS: kairos-init's `pkg/stages/` (`cisHardening`) and
  `pkg/bundled/cloudconfigs/` (`34_cis_faillock_reset.yaml`,
  `35_cis_boot.yaml`); fedora-coreos' OpenSCAP tailoring
  (`bootc/fedora-coreos/sysroot/system/usr/share/xml/scap/fedora-coreos/tailoring.xml`).
  The benchmark: `github.com/dev-sec/cis-dil-benchmark` at the tag
  `test.sh` runs (`controls/`), as Kairos' `tests/cis_test.go` and
  `tests/assets/cis-dil-waivers.yaml`; waivers:
  <https://docs.chef.io/inspec/waivers/>.
- auditd: `github.com/linux-audit/audit-userspace` at Hadron's release
  (`init.d/augenrules`, `audisp/plugins/syslog/`).
- Static tools: `github.com/jqlang/jq` and `github.com/nushell/nushell`
  releases at `JQ` and `NUSHELL`; grype, this repository's
  `containers/grype`.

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
(Containerfile). No Kairos config on the disk either
(`no_default_cloud_config`): credentials come from cloud-init.

Hadron ships no Python. The toolchain image of the same release has it,
built for musl against the base's OpenSSL: the image takes its
interpreter, `libffi` and standard library, less what only builds with
it (`ensurepip`, `idlelib`, `tkinter`, pip). Python then uses the base's
FIPS provider, not the toolchain's newer OpenSSL.

cloud-init is built from its tag with meson, its dependencies from
pip-compile locks with hashes (`cloud-init/*.txt`, Renovate's
`pip-compile` manager regenerates them from the `.in` files), wheels
only. Left out of upstream's requirements: `oauthlib` (MAAS, webhook
reporting) and `jsonschema` (the optional schema check, whose `rpds-py`
is Rust).

- Upstream's units start each stage with `nc -U`; Hadron has no netcat.
  `usr/lib/hadron/cloud-init-stage` speaks the same socket protocol, as
  upstream's breaking changes suggest for a distribution without
  OpenBSD's netcat.
- `cloud.cfg` is the image's, not meson's render of upstream's template
  for an unknown distribution. `distro: arch`: systemd's tools only, it
  writes `/etc/hostname`, reads it back and applies it with
  `hostnamectl`. Not `photon`: it reads the hostname with `hostname -f`,
  which Hadron's coreutils rejects, and the boot ends `degraded`.
- Modules: only what Cluster API's kubeadm bootstrap uses. `/etc` is in
  RAM: the modules writing there run `always`, from the instance's
  cached user data; `runcmd` (kubeadm) runs once per instance, its
  record in persistent `/var/lib/cloud`. The hostname's record is
  removed at boot (`usr/lib/tmpfiles.d/cloud-init-hostname.conf`), or
  `set_hostname` would see nothing to set on the RAM `/etc/hostname`.
- Datasources: `ConfigDrive` and `OpenStack` (Cluster API's VMs),
  `NoCloud` (`vm.sh`). The network is the image's networkd files.

The `check` stage runs upstream's unit tests on the image's Python:
upstream tests on glibc and older Pythons. Each test deselected in
`test/cloud-init/deselect.txt` carries its reason (a Python change, an
order or timing dependence under `pytest -n auto` and emulation).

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
- `system/etc/issue`, `system/etc/issue.net`,
  `system/etc/profile.d/tmout.sh`,
  `system/usr/lib/sysctl.d/{990-cis,995-ipv6,996-bbr,997-netdev}.conf`.
- `system/usr/lib/modprobe.d/hardening.conf`: not `usb-storage`, `uas`
  nor `squashfs`, which Hadron's kernel builds in.
- `system/etc/audit/rules.d/*.rules`: not NetworkManager's folders
  ("CIS").
- `system/usr/libexec/{grype-scan,audit-metrics,zram-metrics,wx-remount}`,
  their units, `system/usr/share/nushell/prometheus.nu` and
  `system/usr/share/grype/ignore.yaml`: rewritten where the bases differ
  ("Tools", "W^X", "Swap").
- `vm/usr/lib/systemd/network/99-vm-dhcp.network`.

### CIS

Two sets, kairos-init's (`--fips`, its CIS hardening) and fedora-coreos'
(its OpenSCAP tailoring, CIS Fedora level 2), copied after it: where
both write a key, ours is what remains.

- `net.ipv4.conf.all.rp_filter`: kairos-init sets `2`. The kernel applies
  the higher of `all` and the link's, so Cilium's links, which it sets to
  `0`, would filter in loose mode (egress gateway, asymmetric return
  paths). `990-cis.conf`, read after `99-kairos-cis.conf`, sets `all` to
  `0`; `default` keeps `2` for the node's own links.
- auditd: our rules alone. kairos-init's `50-kairos.rules` holds rules
  ours hold too: auditctl refuses each one ("Rule exists"), and exits 1
  even with `-c`, which fails `audit-rules.service`. Ours cover it but
  for the watches of files Hadron lacks (SELinux, `faillog`, `tallylog`)
  and `/etc/networks`. Not NetworkManager's folders either: the kernel
  refuses a watch whose parent folder is missing; Hadron's network,
  `/etc/systemd/network`, is watched instead. The syslog plugin sends the
  records to the journal; `systemd-journald-audit.socket`, which copies
  the kernel's, is masked.
- PAM: `nullok` off `pam_unix`, `pam_loginuid` required (a session
  without a login uid would escape the rules, which skip `auid=unset`).
  No `pam_tty_audit`: Hadron has none.
- Kept as kairos-init sets them: `fs.suid_dumpable = 0` and core dumps
  off for login sessions (Hadron has no systemd-coredump:
  `kernel.core_pattern` is `|/bin/false`); `PASS_MAX_DAYS 60`, which
  applies to accounts `useradd` makes, none here (`rootless` comes from
  sysusers, its password never expires: a check); Hadron's `UMASK 077`
  and `/etc/profile`'s `umask 027`; journald's `Storage=persistent`
  `Compress=yes`; the module blocklist, pwquality, faillock, pwhistory,
  `su` to `wheel`, `34_cis_faillock_reset.yaml`, `35_cis_boot.yaml`.
- Not ported from fedora-coreos: `coredump.conf.d` (no systemd-coredump),
  `securetty` (no PAM module reads it, and Hadron has none),
  `profile.d/umask.sh` (`/etc/profile` sets it), `journald.conf`
  (kairos-init's), chrony (systemd-timesyncd, `timesyncd.conf.d`, with
  fedora-coreos' servers).
- **The benchmark: dev-sec's `cis-dil-benchmark`, as Kairos tests
  Hadron, not OpenSCAP.** ComplianceAsCode has a profile per
  distribution, none for Hadron: its rules check the OS first, and many
  read an rpm or dpkg database Hadron lacks. The CIS Distribution
  Independent Linux benchmark reads the system itself. `test.sh cis`
  runs it with cinc-auditor (InSpec's free build) in its image, over SSH
  into the test VM, as root through `rootless`' sudo; on the host, not
  CI, which has no VM.
- **Level 2**, the benchmark's default, as fedora-coreos' CIS Fedora
  level 2.
- **Each control passes or is waived** (`test/cis-waivers.yaml`), with
  its reason; the profile's own skips pass (a control of what the node
  lacks, `only_if`, or left to a person, "Not implemented"). Most waivers
  name the goss check that covers the control: the benchmark reads
  `sshd_config` but not its drop-ins, `/etc/profile` but not
  `profile.d`, its own text of the audit rules (ours are CIS Fedora's),
  and InSpec knows no package nor service on Hadron (Kairos' tests check
  those on the node, as `test/system/node.yaml`'s "no server nor client
  CIS forbids"). The others are the nodes' choices, as fedora-coreos'
  tailoring: no host firewall (Cilium), no SELinux, `rp_filter`, no
  rsyslog nor cron, auditd suspending rather than halting.
- **Fixed from the benchmark:** Hadron's `sshd_config` was `0644`, its
  `/var/log/lastlog` belonged to gid 406, which no group has.

### W^X

As fedora-coreos: nothing writable at runtime is executed.
`wx-remount` remounts every read-write mount of a filesystem holding
files (`findmnt`), `bind,nosuid,nodev,noexec`: Kairos' layout and
kairos-init's binds change between releases, and a new one must not stay
exec. It runs after `cos-setup-fs.service`, Kairos' fs stage, itself
after `local-fs.target`; mounts made later (logind's `/run/user`)
keep their flags.

An exception is a bind mount with `exec`, ordered after `wx-remount`:

- `/var/lib/cloud` (`var-lib-cloud.mount`): cloud-init executes runcmd
  and its scripts from there, and skips one it can't execute; Cluster
  API's kubeadm bootstrap is a runcmd. Only root writes there.

### Swap

fedora-coreos' zram swap, 20% of RAM, zstd level 5, without
zram-generator, which Hadron lacks: `zram-swap.service` sets the device
up through sysfs (`algorithm_params`, Linux 6.12 and later).

### Tools

`jq` and `nu` (static, upstream's releases, checksums pinned) and
`grype` (this repository's image) for the metrics units and the tests.
Hadron has no package database: grype finds Go modules, Python packages
and binaries by their version strings. Its scan skips the writable
mounts, the node's data. `audit-metrics` reads the kernel's HZ from
`/proc/config.gz`, Hadron's kernel shipping no config file.

### Journal

Persistent, as kairos-init sets it (`Storage=persistent`). After the
switch root, PID 1 stops the initrd's journald and `Restart=` starts the
system's (systemd 262, both arches). That restart is no job:
`systemd-journal-flush.service`'s `After=systemd-journald.service`
doesn't wait for it. On a slow boot (emulated amd64, 5 s for the old
journald to exit) `journalctl --flush` ran first and failed ("Failed to
connect to Varlink socket: Connection refused": journald listens on
`io.systemd.journal` itself, not through a socket unit); the journal
stayed in `/run`. A drop-in retries the flush each second, about 30 s at
most (systemd `src/journal/journalctl-varlink.c`, `action_flush_to_var`).

### Test VM

`vm.sh` boots the disk under QEMU on this host, EFI, accelerated when the
host runs the architecture (HVF on macOS, KVM on Linux), emulated (TCG)
otherwise. cloud-init reads a NoCloud seed, `seed.iso` (`xorriso`), as
it reads a cloud's user data: a test key, through an sshd drop-in that
sorts before `00-hardening.conf` and adds `/etc/ssh/vm-test-keys/%u` to
`AuthorizedKeysFile`, and a file and a command whose results `check`
reads after a reboot (`runcmd` also proves the W^X exception). Not QEMU's `vvfat` folder disk: with one attached,
the first boot's layout stage doesn't add `COS_PERSISTENT` and immucore
fails (`resolving mount source for label "COS_PERSISTENT": partition not
found`).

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
