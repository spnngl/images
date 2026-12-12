#!/usr/bin/env bash
# Puts the image's kernel arguments, /usr/lib/hadron/kargs.d/*.conf, on the
# command line of every boot entry: Kairos' GRUB config builds it in
# setKernelCmd (/etc/cos/bootargs.cfg), from baseCmd. Run by the
# Containerfile, inside the image being built; again by a stage that
# changes kargs.d: the previous arguments are replaced.
#
# A kargs.d file holds arguments separated by blanks, `#` comments. One
# named *-x86_64.conf or *-aarch64.conf applies to that architecture only.
# Files are read in name order: the last console= is /dev/console.
set -euo pipefail

cfg=/etc/cos/bootargs.cfg
arch=$(uname -m)

args=()
for f in /usr/lib/hadron/kargs.d/*.conf; do
    case ${f} in
    *-x86_64.conf | *-aarch64.conf) [[ ${f} == *-"${arch}".conf ]] || continue ;;
    esac
    read -ra a <<<"$(sed 's/#.*//' "${f}" | tr '\n' ' ')"
    args+=("${a[@]}")
done
[[ ${#args[@]} -gt 0 ]] || { echo "error: no kernel argument in /usr/lib/hadron/kargs.d" >&2; exit 1; }

# Two lines after Kairos' `set baseCmd="console=tty1 ...`, in place of ours
# from a previous run. Kairos' line must be there, once: the arguments
# would be lost otherwise.
anchor='^    set baseCmd="console=tty1 '
[[ $(grep -c "${anchor}" "${cfg}") == 1 ]] || { echo "error: ${cfg}: no single baseCmd line" >&2; exit 1; }
tmp=$(mktemp)
awk -v kargs="${args[*]}" -v anchor="${anchor}" '
    /^    set hadronKargs=/ || $0 == "    set baseCmd=\"$baseCmd $hadronKargs\"" { next }
    { print }
    $0 ~ anchor {
        print "    set hadronKargs=\"" kargs "\""
        print "    set baseCmd=\"$baseCmd $hadronKargs\""
    }' "${cfg}" >"${tmp}"
cat "${tmp}" >"${cfg}"
rm "${tmp}"
grep -qxF "    set hadronKargs=\"${args[*]}\"" "${cfg}"
