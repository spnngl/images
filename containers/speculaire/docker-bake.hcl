# speculaire: what to build and with which versions (containers/AGENTS.md).
# Releases: https://github.com/foulsystem/speculaire/releases
# No debian matrix and no Debian arguments: the build stage is Alpine's
# (upstream's build image), the binary is static (REFERENCES.md).
target "speculaire" {
  name       = "speculaire"
  context    = "containers/speculaire"
  dockerfile = "Containerfile"
  matrix = {
    base = [
      # renovate: datasource=github-tags depName=foulsystem/speculaire extractVersion=^v(?<version>.+)$
      { version = "0.3.1", checksum = "702f7d2dc1dd20c34a7ce172e2bca917051926c8" },
    ]
    # The image of upstream's build stage (build/Containerfile), which may
    # be older than its toolchain: the build installs that one. The tag
    # stays (extractVersion matches it only), Renovate moves the digest.
    # A new tag upstream: AGENTS.md, Updates.
    rust = [
      # renovate: datasource=docker depName=rust-1.100.1-alpine packageName=docker.io/library/rust extractVersion=^(?<version>1\.100\.1-alpine)$
      { tag = "1.100.1-alpine", digest = "sha256:1906bb6dd3d6de828a5b0707f06fb35c1f1de4e79c3bceb0193df54e7caa6d32" },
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
