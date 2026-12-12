#!/usr/bin/env bash
# Tests of kairos/hadron on the test VM (vm.sh up): goss suites, in test/,
# one file per layer and suite, and the CIS benchmark.
#
# Usage: [ARCH=amd64|arm64] kairos/hadron/test.sh node|wx|cis
#   node  the booted node: kernel, layout, users, sshd, network, CIS
#   wx    W^X: noexec mounts and their exceptions
#   cis   the CIS Distribution Independent Linux benchmark, level 2, as
#         Kairos tests Hadron: dev-sec's InSpec profile, run by
#         cinc-auditor over SSH; each control passes or has a waiver,
#         with its reason, in test/cis-waivers.yaml (REFERENCES.md, "CIS")
# ARCH picks the VM, as vm.sh's.
set -euo pipefail

cd "$(dirname "$0")/../.."

die() {
    echo "error: $*" >&2
    exit 1
}

[[ ${1:-} =~ ^(node|wx|cis)$ ]] || die "usage: [ARCH=amd64|arm64] $0 node|wx|cis"
command -v docker >/dev/null || die "docker not found: install docker with its buildx plugin"
docker buildx version >/dev/null 2>&1 || die "docker buildx not found: https://docs.docker.com/build/concepts/overview/#install-buildx"
[[ $1 != cis ]] || command -v jq >/dev/null || die "jq not found: brew install jq (macOS), or sudo apt-get install jq"

case "$(uname -m)" in
x86_64) host_arch=amd64 ;;
arm64 | aarch64) host_arch=arm64 ;;
*) die "unsupported host architecture: $(uname -m)" ;;
esac
arch="${ARCH:-${host_arch}}"

vm=kairos/hadron/vm.sh

tmp=$(mktemp -d)
trap 'rm -rf "${tmp}"' EXIT

# The profile Kairos' tests run (tests/cis_test.go), at the same tag.
# cinc-auditor, InSpec's free build, in its image: rootless has passwordless
# sudo. The VM's SSH listens on the host's loopback only: Docker Desktop
# reaches it through host.docker.internal, Docker on Linux from the host's
# network.
cis() {
    local user host port key net=host
    read -r user host port key < <(ARCH="${arch}" "${vm}" target)
    if [[ $(uname -s) == Darwin ]]; then
        host=host.docker.internal net=bridge
    fi
    local status=0
    docker run --rm --network "${net}" \
        -v "${PWD}/${key}:/run/cis/key:ro" \
        -v "${PWD}/kairos/hadron/test/cis-waivers.yaml:/run/cis/waivers.yaml:ro" \
        -v "${tmp}:/run/cis/out" \
        docker.io/cincproject/auditor:7.3.4 exec \
        https://github.com/dev-sec/cis-dil-benchmark/archive/refs/tags/0.4.12.tar.gz \
        --target "ssh://${user}@${host}:${port}" --key-files /run/cis/key --sudo \
        --input cis_level=2 --waiver-file /run/cis/waivers.yaml \
        --reporter cli "json:/run/cis/out/cis.json" --no-color --chef-license accept-silent ||
        status=$?
    # 100: a control failed, 101: one skipped; both judged below.
    [[ ${status} =~ ^(0|100|101)$ ]] || die "cinc-auditor failed (exit ${status})"
    # The verdict: a control passes, or a waiver skips it. The profile's own
    # skips pass too: a control of what the node lacks (only_if), or one
    # the benchmark leaves to a person (Not implemented). A failed result,
    # an other skip (InSpec knows no package nor service on Hadron), or no
    # result fails it.
    local bad
    bad=$(jq -r '.profiles[].controls[]
        | select((.waiver_data.skipped_due_to_waiver // false) | not)
        | select((.results | length) == 0 or any(.results[]; .status == "failed"
            or (.status == "skipped" and ((.skip_message // "") | test("^(Skipped control due to only_if condition|Not implemented)") | not))))
        | "\(.id): \([.results[] | select(.status != "passed") | .message // .skip_message // .code_desc] | unique | join("; ") | .[0:300])"' \
        "${tmp}/cis.json")
    [[ -z ${bad} ]] || die "CIS controls neither passed nor waived:"$'\n'"${bad}"
    echo "CIS: every control passed or waived"
}

if [[ $1 == cis ]]; then
    cis
    exit
fi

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
