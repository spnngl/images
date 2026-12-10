# hadron, Kubernetes nodes on Hadron Linux booted as Kairos images. Stages,
# versions and update rules: kairos/hadron/AGENTS.md and REFERENCES.md.

# Hadron release: the base, ghcr.io/kairos-io/hadron-fips.
variable "HADRON_VERSION" {
  # renovate: datasource=docker depName=ghcr.io/kairos-io/hadron-fips versioning=semver
  default = "v0.8.0"
}

# Kairos release: kairos-init, which turns the base into a Kairos image, and
# AuroraBoot, which disk-image.sh runs. Both are released together, under the
# same tag: one dependency.
variable "KAIROS_VERSION" {
  # renovate: datasource=docker depName=quay.io/kairos/kairos-init versioning=semver
  default = "v4.9.1"
}

# Both architectures, as the nodes. SOURCE_DATE_EPOCH is "0": a per-commit
# value would rebuild every layer.
target "hadron" {
  inherits   = ["kairos"]
  context    = "kairos/hadron"
  dockerfile = "Containerfile"
  platforms  = ["linux/amd64", "linux/arm64"]
  args = {
    HADRON_VERSION    = HADRON_VERSION
    KAIROS_VERSION    = KAIROS_VERSION
    SOURCE_DATE_EPOCH = "0"
  }
  labels = {
    "org.opencontainers.image.title"       = "Hadron ${HADRON_VERSION}"
    "org.opencontainers.image.description" = "Hadron Linux (FIPS) booted as a Kairos ${KAIROS_VERSION} image, for Kubernetes nodes of Cluster API clusters."
    "org.opencontainers.image.url"         = "https://github.com/spnngl/images/tree/main/kairos/hadron"
  }
}
