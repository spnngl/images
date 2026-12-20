# Valgrind: what to build and with which versions
# (containers/AGENTS.md). Releases:
# https://valgrind.org/downloads/current.html
# One target, a flavor per `libc` (containers/valgrind/REFERENCES.md).
# Debian's arguments go to the glibc flavor alone: the musl build stage
# is Alpine's (its FROM line, followed by Renovate's dockerfile
# manager).
# The version is the tag (VALGRIND_<major>_<minor>_<patch>), what
# Renovate's regex versioning reads: `extractVersion` can't turn `_`
# into `.`.

# The tag's version, as `valgrind --version` prints it: the digits of
# VALGRIND_<major>_<minor>_<patch>, dotted. Named for Valgrind: every
# image's Bake file shares one namespace (build-apps.yml,
# policy/conftest.sh).
function "valgrind_version" {
  params = [tag]
  result = replace(trimprefix(tag, "VALGRIND_"), "_", ".")
}

target "valgrind" {
  name       = "valgrind-${libc}"
  context    = "containers/valgrind"
  dockerfile = "Containerfile"
  matrix = {
    libc   = ["glibc", "musl"]
    debian = ["13"]
    base = [
      # renovate: datasource=git-tags depName=valgrind packageName=https://sourceware.org/git/valgrind.git versioning=regex:^VALGRIND_(?<major>\d+)_(?<minor>\d+)_(?<patch>\d+)$ depType=automerge
      { version = "VALGRIND_3_28_1", checksum = "a9959f12df07ff99b17f5c29e091489a8ef962b8" },
    ]
  }
  args = merge(libc == "glibc" ? apt_args(debian) : {}, {
    LIBC          = libc
    BASE_TAG      = base.version
    BASE_VERSION  = valgrind_version(base.version)
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("valgrind", [libc == "glibc" ? valgrind_version(base.version) : "${valgrind_version(base.version)}-musl"])
}
