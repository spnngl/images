# speculaire: what to build and with which versions (containers/AGENTS.md).
# Releases: https://github.com/spnngl/speculaire/releases
# No debian matrix and no Debian arguments: the build stage is Alpine's
# (upstream's build image), the binary is static (REFERENCES.md).
target "speculaire" {
  name       = "speculaire"
  context    = "containers/speculaire"
  dockerfile = "Containerfile"
  matrix = {
    base = [
      # renovate: datasource=github-tags depName=spnngl/speculaire extractVersion=^v(?<version>.+)$
      { version = "0.2.0", checksum = "afc5cb71f926b252abd429f267a299d9abedefac" },
    ]
    # The toolchain of upstream's rust-toolchain.toml, which the build
    # checks; the tag stays (extractVersion matches it only), Renovate
    # moves the digest. A new toolchain: AGENTS.md, Updates.
    rust = [
      # renovate: datasource=docker depName=rust-1.100.1-alpine packageName=docker.io/library/rust extractVersion=^(?<version>1\.100\.1-alpine)$
      { tag = "1.100.1-alpine", digest = "sha256:18f976945a72e7862f00f6aa3b3c96e4abb0db4316dbb098498b0eb1b936c915" },
    ]
  }
  args = {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
    RUST_TAG      = rust.tag
    RUST_DIGEST   = rust.digest
  }
  tags = tags("speculaire", [base.version])
}
