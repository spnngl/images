#!/usr/bin/env bash
# Build kairos/hadron for one architecture, then turn it into a qcow2 disk
# image with AuroraBoot, as OpenStack boots it (EFI).
#
# Usage: kairos/hadron/disk-image.sh <arch> <out>
#   arch  amd64 or arm64
#   out   the disk image: <name>.qcow2, or <name>.qcow2.xz to upload (xz,
#         as fedora-coreos' releases: REFERENCES.md)
# The disk has no Kairos config: credentials come from the runtime, through
# cloud-init (AGENTS.md, "Every image").
#
# The disk boots straight to the active system, with one state slot and no
# recovery partition: nodes are replaced, never upgraded in place
# (REFERENCES.md, "Disk"). Its size is the image's: COS_PERSISTENT grows to
# the disk on first boot.
#
# Needs docker with buildx, jq, qemu-img, and xz for .xz. AuroraBoot runs in
# a privileged container, and reads the image from docker's.
set -euo pipefail

cd "$(dirname "$0")/../.."

die() {
    echo "error: $*" >&2
    exit 1
}

(($# == 2)) || die "usage: $0 amd64|arm64 <out.qcow2>"
arch="$1"
out="$2"
[[ ${arch} == amd64 || ${arch} == arm64 ]] || die "arch must be amd64 or arm64, got ${arch}"
[[ ${out} == *.qcow2 || ${out} == *.qcow2.xz ]] || die "out must end in .qcow2 or .qcow2.xz, got ${out}"

command -v docker >/dev/null || die "docker not found: install docker with its buildx plugin"
docker buildx version >/dev/null 2>&1 || die "docker buildx not found: https://docs.docker.com/build/concepts/overview/#install-buildx"
command -v jq >/dev/null || die "jq not found: brew install jq (macOS), or sudo apt-get install jq"
command -v qemu-img >/dev/null || die "qemu-img not found: brew install qemu (macOS), or sudo apt-get install qemu-utils"
[[ ${out} != *.xz ]] || command -v xz >/dev/null || die "xz not found: brew install xz (macOS), or sudo apt-get install xz-utils"

bake=(docker buildx bake -f docker-bake.hcl -f kairos/docker-bake.hcl -f kairos/hadron/docker-bake.hcl)
# AuroraBoot of the Kairos release that built the image.
kairos_version="$("${bake[@]}" --print --progress=quiet hadron | jq -r '.target.hadron.args.KAIROS_VERSION')"
[[ ${kairos_version} == v* ]] || die "no KAIROS_VERSION in kairos/hadron/docker-bake.hcl"

# One platform, loaded into docker under a local name, for AuroraBoot.
image="localhost/hadron:${arch}"
"${bake[@]}" --set "hadron.platform=linux/${arch}" --set "hadron.tags=${image}" \
    --set hadron.output=type=docker hadron

# In the repository, ignored by git (.gitignore): docker on macOS shares
# the home folder, not /tmp.
mkdir -p kairos/hadron/.work
work="$(mktemp -d kairos/hadron/.work/disk-image.XXXXXX)"
trap 'rm -rf "${work}"' EXIT

# disable_*: no HTTP or netboot server, the disk alone. disk.efi: an EFI
# raw disk, as OpenStack and vm.sh boot it. no_default_cloud_config:
# without a config, AuroraBoot writes one with a user and its password.
docker run --rm --privileged \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v "${PWD}/${work}:/aurora" \
    "quay.io/kairos/auroraboot:${kairos_version}" \
    --set disable_http_server=true \
    --set disable_netboot=true \
    --set "container_image=oci:${image}" \
    --set "arch=${arch}" \
    --set state_dir=/aurora \
    --set disk.efi=true \
    --set disk.boot_active=true \
    --set disk.state_slots=1 \
    --set disk.no_recovery=true \
    --set no_default_cloud_config=true

shopt -s nullglob
raws=("${work}"/kairos-*.raw)
((${#raws[@]} == 1)) || die "expected one kairos-*.raw from AuroraBoot in ${work}, got ${#raws[@]}"
mkdir -p "$(dirname "${out}")"
qemu-img convert -O qcow2 "${raws[0]}" "${out%.xz}"
if [[ ${out} == *.xz ]]; then
    xz -T0 -f "${out%.xz}"
fi
echo "disk image: ${out}"
