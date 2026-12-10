#!/usr/bin/env bash
# Tests of kairos/hadron on the test VM (vm.sh up): goss suites, in test/,
# one file per layer and suite.
#
# Usage: [ARCH=amd64|arm64] kairos/hadron/test.sh node|wx
#   node  the booted node: kernel, layout, users, sshd, network, CIS
#   wx    W^X: noexec mounts and their exceptions
# ARCH picks the VM, as vm.sh's.
set -euo pipefail

cd "$(dirname "$0")/../.."

die() {
    echo "error: $*" >&2
    exit 1
}

[[ ${1:-} =~ ^(node|wx)$ ]] || die "usage: [ARCH=amd64|arm64] $0 node|wx"
command -v docker >/dev/null || die "docker not found: install docker with its buildx plugin"
docker buildx version >/dev/null 2>&1 || die "docker buildx not found: https://docs.docker.com/build/concepts/overview/#install-buildx"

case "$(uname -m)" in
x86_64) host_arch=amd64 ;;
arm64 | aarch64) host_arch=arm64 ;;
*) die "unsupported host architecture: $(uname -m)" ;;
esac
arch="${ARCH:-${host_arch}}"

vm=kairos/hadron/vm.sh

tmp=$(mktemp -d)
trap 'rm -rf "${tmp}"' EXIT
cp -R kairos/hadron/test/. "${tmp}/"
# goss, upstream's static build for the VM's architecture: the image has
# none. The Containerfile's goss-bin stage, which pins the release the
# build checks run.
docker buildx bake -f docker-bake.hcl -f kairos/docker-bake.hcl -f kairos/hadron/docker-bake.hcl \
    --progress=quiet --allow "fs.write=${tmp}" --set "hadron.platform=linux/${arch}" --set hadron.target=goss-bin \
    --set "hadron.output=type=local,dest=${tmp}/goss-bin" hadron
mv "${tmp}/goss-bin/usr/bin/goss" "${tmp}/goss"
rm -rf "${tmp}/goss-bin"
chmod 0755 "${tmp}/goss"

# Runs as root on the VM, the suite's files on stdin. W^X makes every
# writable mount noexec: goss runs from a tmpfs of its own, exec, mounted
# after wx-remount, that goes away with the run. One check at a time: some
# change state, then restore it.
# shellcheck disable=SC2016 # Expanded on the VM.
run='set -euo pipefail
d=/run/goss
if mountpoint -q "${d}"; then umount "${d}"; fi
mkdir -p "${d}"
mount -t tmpfs -o mode=0700,nosuid,nodev,size=64m tmpfs "${d}"
trap "cd / && umount ${d}" EXIT
tar -x --no-same-owner -C "${d}"
cd "${d}"
./goss --gossfile "$1.yaml" validate --max-concurrent 1 --format documentation --no-color'

# ustar, no macOS metadata: GNU tar on the VM reads it without warnings.
COPYFILE_DISABLE=1 tar --format ustar -C "${tmp}" -cf - . |
    ARCH="${arch}" "${vm}" ssh "sudo bash -c $(printf %q "${run}") _ $1"
