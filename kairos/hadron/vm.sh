#!/usr/bin/env bash
# Test VM of kairos/hadron: QEMU with EFI on this host, accelerated when the
# VM's architecture is the host's (hvf on macOS, KVM on Linux), emulated
# (TCG) otherwise.
#
# Usage: [ARCH=amd64|arm64] kairos/hadron/vm.sh <command>
#   disk    build the test disk: disk-image.sh with a config giving
#           `rootless` a throwaway SSH key (stops the VM)
#   up      boot a fresh VM from the test disk (replaces a running one)
#   check   boot a fresh VM and run the build check on it (AGENTS.md):
#           test.sh node, then a reboot keeps /var and the machine ID
#   ssh     run a command on the VM, or a script read from stdin when there
#           is no command
#   reboot  reboot the VM, wait until it answers over SSH again
#   log     print the VM's serial console
#   down    stop the VM and delete its overlay; the test disk stays
# ARCH defaults to the host's. One VM per architecture, both can run: SSH
# on 127.0.0.1:2222 (amd64) or 2223 (arm64), the Kubernetes API on 6443
# or 6444. Files in kairos/hadron/.work/vm-<arch>/.
set -euo pipefail

cd "$(dirname "$0")/../.."

die() {
    echo "error: $*" >&2
    exit 1
}

case "$(uname -m)" in
x86_64) host_arch=amd64 ;;
arm64 | aarch64) host_arch=arm64 ;;
*) die "unsupported host architecture: $(uname -m)" ;;
esac
arch="${ARCH:-${host_arch}}"
case "${arch}" in
amd64) qemu=qemu-system-x86_64 ssh_port=2222 api_port=6443 ;;
arm64) qemu=qemu-system-aarch64 ssh_port=2223 api_port=6444 ;;
*) die "ARCH must be amd64 or arm64, got ${arch}" ;;
esac

dir="kairos/hadron/.work/vm-${arch}"
# Itself, from the repository root (cd above): $0 may be relative.
self=kairos/hadron/vm.sh

ssh_vm() {
    # Timeouts: QEMU's port forward accepts the connection even while the
    # VM reboots, and a session the reboot cuts never closes.
    ssh -i "${dir}/key" -p "${ssh_port}" -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o BatchMode=yes \
        -o ConnectTimeout=10 -o ServerAliveInterval=10 -o ServerAliveCountMax=6 \
        rootless@127.0.0.1 "$@"
}

disk() {
    command -v ssh-keygen >/dev/null || die "ssh-keygen not found: install OpenSSH"
    # The VM holds a lock on its backing disk.
    down_vm
    mkdir -p "${dir}"
    [[ -f ${dir}/key ]] || ssh-keygen -q -t ed25519 -N '' -C vm-test -f "${dir}/key"
    # sshd reads keys from the image only (sysroot/system/etc/ssh/
    # sshd_config.d/00-hardening.conf): the test key gets its own folder,
    # through a drop-in sorting before 00-hardening.conf (sshd keeps the
    # first AuthorizedKeysFile). Not /etc/ssh/authorized_keys:
    # test/system/node.yaml checks that sshd ignores it. Written in the
    # initramfs, before sshd starts.
    cat >"${dir}/cloud-config.yaml" <<EOF
#cloud-config
stages:
  initramfs:
    - name: vm.sh test key
      files:
        - path: /etc/ssh/sshd_config.d/0-vm-test.conf
          permissions: 0600
          content: |
            AuthorizedKeysFile /usr/lib/ssh/authorized_keys/%u /etc/ssh/vm-test-keys/%u
        - path: /etc/ssh/vm-test-keys/rootless
          permissions: 0644
          content: |
            $(cat "${dir}/key.pub")
EOF
    kairos/hadron/disk-image.sh "${arch}" "${dir}/disk.qcow2" "${dir}/cloud-config.yaml"
}

up() {
    command -v "${qemu}" >/dev/null || die "${qemu} not found: brew install qemu (macOS), or sudo apt-get install qemu-system"
    command -v qemu-img >/dev/null || die "qemu-img not found: brew install qemu (macOS), or sudo apt-get install qemu-utils"
    [[ -f ${dir}/disk.qcow2 ]] || die "${dir}/disk.qcow2 not found, run: ARCH=${arch} ${self} disk"
    down_vm

    # EDK2, as QEMU ships it: Homebrew's and Debian's share/qemu.
    local fw
    fw="$(dirname "$(command -v "${qemu}")")/../share/qemu"
    local machine cpu accel code vars
    case "${arch}" in
    amd64) machine=q35 code=edk2-x86_64-code.fd vars=edk2-i386-vars.fd ;;
    arm64) machine=virt code=edk2-aarch64-code.fd vars=edk2-arm-vars.fd ;;
    esac
    [[ -f ${fw}/${code} ]] || die "${fw}/${code} not found: brew install qemu (macOS), or sudo apt-get install qemu-efi-aarch64 ovmf"
    accel=tcg
    if [[ ${arch} == "${host_arch}" ]]; then
        if [[ $(uname -s) == Darwin ]]; then
            accel=hvf
        elif [[ -w /dev/kvm ]]; then
            accel=kvm
        fi
    fi
    cpu=host
    [[ ${accel} != tcg ]] || cpu=max

    # A copy-on-write overlay, bigger than the image: COS_PERSISTENT grows
    # on first boot.
    rm -f "${dir}/overlay.qcow2"
    qemu-img create -q -f qcow2 -b disk.qcow2 -F qcow2 "${dir}/overlay.qcow2" 40G
    cp "${fw}/${vars}" "${dir}/vars.fd"
    : >"${dir}/console.log"

    # virtio disk and NIC, as OpenStack's defaults.
    "${qemu}" \
        -machine "${machine},accel=${accel}" -cpu "${cpu}" -smp 4 -m 4096 \
        -drive "if=pflash,format=raw,readonly=on,file=${fw}/${code}" \
        -drive "if=pflash,format=raw,file=${dir}/vars.fd" \
        -drive "if=virtio,format=qcow2,file=${dir}/overlay.qcow2" \
        -netdev "user,id=net0,hostfwd=tcp:127.0.0.1:${ssh_port}-:22,hostfwd=tcp:127.0.0.1:${api_port}-:6443" \
        -device virtio-net-pci,netdev=net0 \
        -device virtio-rng-pci \
        -display none -serial "file:${dir}/console.log" \
        -daemonize -pidfile "${dir}/qemu.pid"

    # Emulation boots several times slower.
    local wait=300
    [[ ${accel} != tcg ]] || wait=1800
    for _ in $(seq "$((wait / 5))"); do
        if ssh_vm true 2>/dev/null </dev/null; then
            echo "VM is up (${arch}, ${accel})"
            return
        fi
        sleep 5
    done
    die "no SSH after ${wait} s, console:" "$(tail -n 60 "${dir}/console.log")"
}

down_vm() {
    local pid
    pid=$(cat "${dir}/qemu.pid" 2>/dev/null || true)
    if [[ -n ${pid} ]] && kill -0 "${pid}" 2>/dev/null; then
        kill "${pid}"
        while kill -0 "${pid}" 2>/dev/null; do sleep 1; done
    fi
}

check() {
    up
    kairos/hadron/test.sh node
    # The layout (sysroot/system/system/oem/02_hadron_layout.yaml): /var
    # and the machine ID outlive a reboot.
    local before after
    before=$(ssh_vm 'cat /etc/machine-id' </dev/null)
    ssh_vm 'sudo install -D -m 0644 /etc/machine-id /var/lib/vm-test/machine-id' </dev/null
    "${self}" reboot
    after=$(ssh_vm 'cat /etc/machine-id /var/lib/vm-test/machine-id' </dev/null)
    [[ ${after} == "${before}"$'\n'"${before}" ]] ||
        die "the machine ID, then /var/lib/vm-test's copy, changed on reboot: ${before}, then ${after}"
    kairos/hadron/test.sh node
}

case "${1:-}" in
disk) disk ;;
up) up ;;
check) check ;;
ssh)
    shift
    ssh_vm "$@"
    ;;
reboot)
    # The SSH session dies with the VM: its exit status says nothing.
    ssh_vm 'sudo systemctl reboot' </dev/null || true
    sleep 20
    for _ in $(seq 360); do
        if ssh_vm true 2>/dev/null </dev/null; then
            exit 0
        fi
        sleep 5
    done
    die "the VM didn't come back, console:" "$(tail -n 40 "${dir}/console.log")"
    ;;
log) cat "${dir}/console.log" ;;
down)
    down_vm
    rm -f "${dir}"/{overlay.qcow2,vars.fd,console.log,qemu.pid}
    ;;
*) die "usage: [ARCH=amd64|arm64] $0 disk|up|check|ssh [command...]|reboot|log|down" ;;
esac
