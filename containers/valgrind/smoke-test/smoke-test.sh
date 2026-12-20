#!/usr/bin/env bash
# Smoke test of a Valgrind install, run by the Containerfile's build
# stage: the clients are the build stage's libc's, which the image's
# flavor serves (containers/valgrind/AGENTS.md).
#
# Usage: containers/valgrind/smoke-test/smoke-test.sh <install root>
#   <install root>: the folder holding usr/bin and usr/libexec/valgrind
# Needs BASE_VERSION (as Bake gives it), bash, gcc, readelf, grep, head,
# mktemp, timeout, xargs, /bin/true.
set -euo pipefail

root="${1:?usage: smoke-test.sh <install root>}"
: "${BASE_VERSION:?build with docker buildx bake, see containers/AGENTS.md}"
here="$(dirname "${BASH_SOURCE[0]}")"

# The launcher runs the tools of VALGRIND_LIB instead of its baked
# prefix; vgdb execs the `valgrind` of PATH.
export VALGRIND_LIB="${root}/usr/libexec/valgrind"
export PATH="${root}/usr/bin:${PATH}"

work="$(mktemp -d)"
# On a failure: the logs, then every process this script started.
cleanup() {
    local status=$?
    if ((status != 0)); then cat "${work}"/*.log >&2 || true; fi
    jobs -p | xargs -r kill 2>/dev/null || true
    rm -rf "${work}"
}
trap cleanup EXIT

[ "$(valgrind --version)" = "valgrind-${BASE_VERSION}" ]

# Static: no INTERP program header and no NEEDED library, so the
# programs run on any libc or none. Left out: the preloads, shared
# objects loaded into the client, and getoff, which reads the client's
# dynamic linker (dlinfo), dynamic by design and run only for gdb's
# thread-local queries. ELF by its magic; readelf runs on its own line,
# so that a missing or failing readelf fails the test.
for file in "${root}"/usr/bin/* "${VALGRIND_LIB}"/*; do
    case "${file}" in *.so | */getoff-*) continue ;; esac
    [ -f "${file}" ] || continue
    [[ "$(head -c4 "${file}")" == $'\x7fELF' ]] || continue
    headers="$(readelf -ldW "${file}")"
    if grep -Eqw 'INTERP|NEEDED' <<<"${headers}"; then
        echo "${file}: dynamic" >&2
        exit 1
    fi
done

gcc -O0 -g -o "${work}/leak" "${here}/leak.c"

# Memcheck finds both errors, and --error-exitcode turns them into the
# exit status.
status=0
valgrind --error-exitcode=99 --leak-check=full --log-file="${work}/leak.log" "${work}/leak" || status=$?
[ "${status}" = 99 ]
grep -F 'Invalid read of size 1' "${work}/leak.log"
grep -F 'definitely lost: 16 bytes in 1 blocks' "${work}/leak.log"

# The libc's own code, with no error: the preloads, the redirections of
# ld.so's functions and default.supp, on the flavor's libc.
valgrind --error-exitcode=99 --log-file="${work}/true.log" /bin/true
grep -F 'ERROR SUMMARY: 0 errors' "${work}/true.log"

# A second tool: none, which loads no preload.
valgrind --tool=none --error-exitcode=99 /bin/true

# vgdb: a client stopped at its first instruction answers a monitor
# command, then is killed (Valgrind exits 0 on the request). timeout: a
# client that never answers or never dies ends with a non-zero status.
limit=60
timeout "${limit}" valgrind --vgdb=yes --vgdb-error=0 --vgdb-prefix="${work}/vgdb" \
    --log-file="${work}/vgdb.log" "${work}/leak" &
client=$!
vgdb --vgdb-prefix="${work}/vgdb" --wait="${limit}" v.info n_errs_found | grep -F n_errs_found
vgdb --vgdb-prefix="${work}/vgdb" v.kill
wait "${client}"
