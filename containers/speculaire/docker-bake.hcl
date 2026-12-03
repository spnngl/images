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
      { version = "0.1.1", checksum = "6e88076645612b9fb42a3841093b434a466d701d" },
    ]
    # The toolchain of upstream's rust-toolchain.toml, which the build
    # checks; the tag stays (extractVersion matches it only), Renovate
    # moves the digest. A new toolchain: AGENTS.md, Updates.
    rust = [
      # renovate: datasource=docker depName=rust-1.99.1-alpine packageName=docker.io/library/rust extractVersion=^(?<version>1\.99\.1-alpine)$
      { tag = "1.99.1-alpine", digest = "sha256:44819b27be4c97b0e4d7203bd2e02c4820f97700211b6a37fb4c246a2de59383" },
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
