# valgrind

Valgrind from source, a Containerfile on `scratch`, every program
static: a toolbox that other images' debug stages `COPY --from`. Two
flavors, by the libc of the clients (the programs run under Valgrind):
glibc, tagged `<BASE_VERSION>`, and musl, `<BASE_VERSION>-musl`. The
latest release only, 64-bit only. Runtime contract: the Containerfile's
header. Upstream sources and the reason for each choice:
[REFERENCES.md](REFERENCES.md).

## Rules

- **Pick the flavor of the client's libc:** the preloads and
  `default.supp` are built for one libc.
- **Static means no `INTERP` program header and no `NEEDED` library**
  (`readelf -ld`): the launcher, `vgdb` and the tools. The preloads
  (`vgpreload_*.so`) and `getoff-*` are shared by design; the smoke test
  names both.
- **Upstream's flags, plus Alpine's two:** upstream sets the flags the
  freestanding tools need; the musl toolchain stage's `CFLAGS`
  (`-no-pie -U_FORTIFY_SOURCE`) adds the APKBUILD's (`REFERENCES.md`).
- **`--network=none` on every `RUN` after the `ADD`:** the source is
  the only download, and a new tag automerges with no 3-day wait
  (`REFERENCES.md`).
- **Done when**, for each flavor, the build and its structure test
  pass: the build stage's smoke test (the version, the static check,
  memcheck's errors and leak on a client, a clean `/bin/true` under
  memcheck and under `--tool=none`, a `vgdb` query on a running client
  that then exits), the hardened `docker run` of the Containerfile's
  header with a callgrind run (its output file lands in the working
  folder), `/bin/sh` absent, and memcheck run in the client's own image
  after `COPY --from` (`debian:trixie-slim` with `libc6-dbg`, `alpine`),
  on amd64 and arm64. Musl first: Alpine's `valgrind` package lags
  upstream, so the smoke test is the only evidence a new release works
  there. amd64 is done when CI's native amd64 build is green: Valgrind
  is unreliable under QEMU.

## Updates

Renovate proposes each tag (`VALGRIND_<major>_<minor>_<patch>`) and
fills in the checksum, the tag's peeled commit. Patch and minor releases
are automerged on the smoke test, a major waits for review. Without
Renovate: `git ls-remote --tags https://sourceware.org/git/valgrind.git
'VALGRIND_*'`, the commit on the `^{}` line. Release notes: `NEWS` at
the tag. A failing musl build after a bump means upstream changed what
Alpine's patches or flags handle: compare with the `main/valgrind`
`APKBUILD` of the newest Alpine. A failing static check means a new
program in `libexec/valgrind` links libc: add its relink to the build
`RUN` (the build copies `valgrind` and `vgdb` alone from `/usr/bin`, so
a new program there goes unnoticed). A new glibc in Debian changes
`default.supp` and what a client image needs: re-run the `COPY --from`
test.
