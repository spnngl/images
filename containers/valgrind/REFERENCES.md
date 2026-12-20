# valgrind: references

Upstream's files are cited by symbol: read them at the tag the Bake file
pins.

## Sources

- Upstream: `sourceware.org/git/valgrind.git` at tag
  `VALGRIND_<major>_<minor>_<patch>` (annotated tag, peeled commit
  checked):
  `autogen.sh`, `configure.ac` (`v_major_ver`, the version;
  `$CC -dumpmachine`, `MUSL_LIBC`, `musl.supp`, `glibc-2.X.supp`, the
  libc detection; `FLAG_FNO_STACK_PROTECTOR`; `LDFLAG_NO_PIE`, which
  only the tests use), `Makefile.all.am` (`AM_CFLAGS_BASE`, whose
  `@FLAG_FNO_STACK_PROTECTOR@` upstream passes itself; the preloads are
  shared objects), `Makefile.tool.am` (`TOOL_LDFLAGS_COMMON_LINUX`: the
  tools static, `-static -nodefaultlibs -nostartfiles`),
  `coregrind/Makefile.am` (`VG_LIBDIR`, baked into the launcher; the
  launcher and `vgdb` link libc), `coregrind/launcher-linux.c` (execs
  `$VALGRIND_LIB/<tool>-<platform>`), `coregrind/vgdb.c` (execs
  `valgrind` from `PATH`), `coregrind/m_main.c`,
  `coregrind/m_libcfile.c` (the fake `/proc` files in `$TMPDIR`, fatal
  if unwritable),
  `coregrind/m_redir.c` (`GLIBC_MANDATORY_STRLEN_REDIRECT`),
  `coregrind/vgdb-invoker-ptrace.c` (ptrace on a blocked client),
  `coregrind/m_gdbserver/target.c` and `auxprogs/getoff.c` (`getoff`,
  the dynamic helper for gdb's thread-local queries),
  `README_PACKAGERS` (prefix baked in, strip nothing in `libexec`,
  `--enable-lto=yes`, ld.so symbols), `docs/Makefile.am` (man pages
  need xsltproc), `docs/xml/FAQ.xml` (no replacement in a statically
  linked client), `COPYING`
- Releases: <https://valgrind.org/downloads/current.html>, `NEWS` at the
  tag
- Musl: `github.com/alpinelinux/aports`, `main/valgrind/APKBUILD`
  (`CFLAGS`, `makedepends`, `!strip` and the manual
  `scanelf ... | xargs strip` of `/usr/bin`); its `pkgver` lags
  upstream, so no distribution serves a new release on musl
- Debian: `libc6-dbg` (ld.so's symbols), `valgrind`'s package depends
  on it for the same reason
- SBOM: scanners read the build stage's package list
  (`BUILDKIT_SBOM_SCAN_STAGE`)
- Renovate: `.github/REFERENCES.md` (`minimumReleaseAge`, the `git-tags`
  datasource)

## Decisions

- **A Containerfile on `scratch`:** every program is static, so no
  runtime package is needed; the preloads (`vgpreload_*.so`) are
  loaded into the client, never run by the image.
- **Two flavors, one Containerfile:** the preloads and `default.supp`
  are built for the build stage's libc, and Valgrind's `configure`
  reads that libc once. A `toolchain-glibc` stage (`debian:trixie-slim`,
  packages from the snapshot, as `containers/memcached`) and a
  `toolchain-musl` stage (`alpine`, its digest, packages unpinned, as
  `containers/git`: Alpine keeps only each package's newest build) hold
  the packages and flags alone; the one `build` stage (`FROM
  toolchain-${LIBC}`, a global `ARG LIBC` with no default, as `FROM
  natives-${TARGETARCH}` in `containers/mjolnir`) runs the same steps
  on each. One final stage, so the contract is written once.
  `check=skip=InvalidDefaultArgInFrom` silences the linter on the
  missing default (the build fails without Bake instead).
- **Tags `<version>` (glibc) and `<version>-musl`:** glibc serves this
  repository's images (Debian, distroless), so it takes the plain tag;
  the suffix follows the `-alpine` convention of upstream images.
- **Alpine, not Debian's `musl-gcc`:** `configure` detects musl by
  `$CC -dumpmachine`, which says gnu for the wrapper.
- **Debian installs `libc6-dbg`:** Debian's ld.so is stripped, and
  Valgrind exits at startup when it can't redirect ld.so's `strlen`
  (`README_PACKAGERS`; mandatory on arm64 and amd64 in
  `coregrind/m_redir.c`). The smoke test's glibc clients need it, and so
  do the client images (the Containerfile's header).
- **`-no-pie -U_FORTIFY_SOURCE` on Alpine, as its APKBUILD:**
  - `-no-pie`: Alpine's gcc links every `-static` program as
    `-pie -z text`, and the tools are static executables at a fixed
    address: their link fails with `read-only segment has dynamic
    relocations`. The launcher and `vgdb` still come out static-pie
    (`-static-pie` comes later on their link line, and gcc keeps the
    last).
  - `-U_FORTIFY_SOURCE`: `build-base` pulls `fortify-headers`, so
    Alpine's gcc defines `_FORTIFY_SOURCE=2` at `-O1` and up, and the
    helgrind and drd preloads include libc headers.
  - Not `-fno-stack-protector`, the APKBUILD's third: upstream passes
    it (`AM_CFLAGS_BASE`, reaching the tools and the preloads).
  - Debian's gcc needs no flag: no `dpkg-buildflags`.
- **`configure --prefix=/usr --enable-lto=yes --enable-only64bit`,
  both flavors:** the prefix is compiled into the launcher, the image
  installs there and `COPY --from` keeps the paths; LTO as
  `README_PACKAGERS` recommends; no x86 tools on amd64.
- **Alpine's build packages:** GNU `sed` (`configure` fails with
  busybox's), `perl`, `linux-headers` (the tools' system call numbers),
  as its package does.
- **Static launcher and `vgdb`:** after `make`, `rm coregrind/valgrind
  coregrind/vgdb` and `make -C coregrind valgrind vgdb
  LDFLAGS=-static-pie`: they link libc, and a static image has none.
  They call no NSS function, `dlopen` or `getaddrinfo`, so static glibc
  is safe. `-static-pie` keeps ASLR, as `containers/git`; it linked on
  both libcs. Only these two programs: `LDFLAGS=-static` at `configure`
  reaches the preloads' `-shared` link.
- **`getoff-*` shipped, dynamic:** it reads the client's dynamic linker
  (`dlinfo`, `RTLD_DI_TLS_MODID`) and runs only for gdb's thread-local
  queries; it needs a dynamic linker to ask. It is dropped from the
  static check, not from the image: the destination image has a libc, as
  every `COPY --from` target. On glibc it links the build stage's libc
  (trixie's), so it may fail on a client image with an older glibc. On
  musl `configure` doesn't define `HAVE_DLINFO_RTLD_DI_TLS_MODID`
  (musl's `dlinfo` has no such request), so `getoff` prints nothing
  there.
- **`BUILDKIT_SBOM_SCAN_STAGE=true`:** the libc linked into the launcher
  and `vgdb` stays visible to scanners, which can't see it in the
  binaries (precedent: `containers/git`).
- **Version is the git tag, as the Bake version:** Renovate's
  `extractVersion` can't turn `_` into `.`; regex versioning reads the
  tag (precedent: OpenSSH in `containers/git/docker-bake.hcl`). The
  `valgrind_version` function derives `BASE_VERSION` and the image
  tags; `BASE_TAG` is the git ref.
- **Source from git, not the tarball:** the commit is the checksum
  (`ADD --checksum`), what `git-tags` gives Renovate (the peeled commit
  of an annotated tag; BuildKit accepts it). The tarball has only md5
  and sha1, which Renovate can't follow. The checkout lacks the tarball's
  generated files: the build runs `autogen.sh` (autoconf, automake). No
  `.git` needed: `configure.ac` holds the version.
- **Automerge with no 3-day wait, `--network=none` after the source:**
  the `git-tags` datasource gives Renovate no release dates, so
  `minimumReleaseAge` can't hold a tag (Renovate holds an update with no
  date, which would stop every bump), and Valgrind is the one upstream
  here that automerges with no cooldown. Every `RUN` after the `ADD` has
  `--network=none`, as `containers/trivy`: a malicious tag's build
  can't download or send anything. What it can still change is what
  ships, which the smoke test and the structure test check.
- **Built and tested as UID 65532:** the source is copied to a folder
  the user owns, as `containers/memcached`, because `autogen.sh` writes
  into the tree.
- **An allowlist copied into `/out`, not `make install` in place:** the
  image holds what the runtime contract names: `valgrind` and `vgdb`
  stripped (the launchers need no symbols; Alpine's APKBUILD strips
  `/usr/bin` the same way); `libexec/valgrind` as installed, since
  `README_PACKAGERS` says to strip nothing there, with its static
  libraries (`*.a`, for building tools) removed; the licenses. The man
  pages, the scripts (Python, Perl, sh) and the headers are left out.
- **`/tmp` in the image, mode 1777, the working folder:** Valgrind fails
  at startup without a writable `$TMPDIR`; the user is not root, and
  `--read-only` needs a `--tmpfs` over it. callgrind, cachegrind,
  massif and dhat write `<tool>.out.<pid>` into the working folder,
  which is `/` (root's) otherwise: `WORKDIR /tmp`.
- **`ENTRYPOINT ["/usr/bin/valgrind"]`, no `CMD`:** the client is always
  the user's.
- **Static clients only under `docker run`:** scratch has no `ld.so`.
  The preloads load through `ld.so`, so none is loaded for a static
  client: Memcheck sees none of its heap, and on static glibc its
  unreplaced string functions raise false errors (`docs/xml/FAQ.xml`),
  so the useful tools are `none`, cachegrind and callgrind. The debug
  stages are the main use.
- **No capability, no-new-privileges:** only `vgdb` attaching to a
  client blocked in a system call needs ptrace (`--cap-add SYS_PTRACE`),
  stated in the header.
- **One smoke test for both flavors:** `smoke-test/` (a bash script and
  a C client), bind-mounted in each build stage (`RUN --mount=type=bind`,
  as `containers/bazarr`, whose `.dockerignore` lets it in), bash added
  to Alpine's packages, so shellcheck covers the script. What it runs is
  in `AGENTS.md`; the reasons are here. Upstream's regression suite is
  left to upstream's CI. Patch and minor releases automerge on it, and
  on musl it is the only evidence a new release works. Memcheck and
  `none` run: they cover the launcher, the core preloads and both
  libcs' redirections; the other tools share the launcher and the
  build.
- **Big image tests** (`containers/AGENTS.md`, "Tests"): it ships a
  second program, preloaded libraries and suppression files; the
  structure test checks the user, the working folder, the modes of the
  programs and of `/tmp`, the entrypoint and the empty command, and runs
  the launcher and a tool on `vgdb`.
- **No `HEALTHCHECK`:** a command-line tool.
- **License:** `GPL-2.0-or-later`; `COPYING` and `AUTHORS` in
  `/usr/share/doc/valgrind/`. `COPYING.DOCS` covers documentation not
  shipped.
