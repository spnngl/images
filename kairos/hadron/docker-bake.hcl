# hadron, Kubernetes nodes on Hadron Linux booted as Kairos images. Stages,
# versions and update rules: kairos/hadron/AGENTS.md and REFERENCES.md.

# Hadron release: the base, ghcr.io/kairos-io/hadron-fips, and the toolchain
# of the same release, ghcr.io/kairos-io/hadron-toolchain (Python for
# cloud-init), published together under one tag: one dependency.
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

# cloud-init, built from its tag; checksum: the tag's commit, which the
# build checks.
variable "CLOUD_INIT" {
  type = object({ version = string, checksum = string })
  # renovate: datasource=github-tags depName=canonical/cloud-init versioning=loose extractVersion=^(?<version>\d+\.\d+(\.\d+)?)$
  default = { version = "26.2", checksum = "0578e3b752afe67d8366300841e1252cb987f91f" }
}

# jq and Nushell, upstream's static builds; checksum: the sha256 of the
# release's checksum file, which the build checks each archive against.
variable "JQ" {
  type = object({ version = string, checksum = string })
  # renovate: datasource=github-release-attachments depName=jqlang/jq versioning=regex:^jq-(?<major>\d+)\.(?<minor>\d+)(\.(?<patch>\d+))?$
  default = { version = "jq-1.8.2", checksum = "dc86824a41c165ece971ff691aff6e08bbfe6e1d1f531688b47ee78c283a85cd" }
}

variable "NUSHELL" {
  type = object({ version = string, checksum = string })
  # renovate: datasource=github-release-attachments depName=nushell/nushell
  default = { version = "0.117.0", checksum = "b7261d7a734d4382f43389f7d35a2578883e51f0bb6bb462a1091aa75d39b839" }
}

# Both architectures, as the nodes. SOURCE_DATE_EPOCH is "0": a per-commit
# value would rebuild every layer.
target "hadron" {
  inherits   = ["kairos"]
  context    = "kairos/hadron"
  dockerfile = "Containerfile"
  platforms  = ["linux/amd64", "linux/arm64"]
  tags       = tags("hadron", [HADRON_VERSION])
  args = {
    HADRON_VERSION      = HADRON_VERSION
    KAIROS_VERSION      = KAIROS_VERSION
    CLOUD_INIT_VERSION  = CLOUD_INIT.version
    CLOUD_INIT_CHECKSUM = CLOUD_INIT.checksum
    JQ_VERSION          = trimprefix(JQ.version, "jq-")
    JQ_CHECKSUM         = JQ.checksum
    NUSHELL_VERSION     = NUSHELL.version
    NUSHELL_CHECKSUM    = NUSHELL.checksum
    SOURCE_DATE_EPOCH   = "0"
  }
  labels = {
    "org.opencontainers.image.title"       = "Hadron ${HADRON_VERSION}"
    "org.opencontainers.image.description" = "Hadron Linux (FIPS) booted as a Kairos ${KAIROS_VERSION} image, for Kubernetes nodes of Cluster API clusters."
    "org.opencontainers.image.url"         = "https://github.com/spnngl/images/tree/main/kairos/hadron"
  }
}

# The goss checks, cloud-init's unit tests and their verdict (the
# Containerfile's reports stage), of the image above, exported to reports/:
# summary.txt, and failed only when a check or a test failed.
# build-kairos.yml builds it with the image, sharing its stages. No
# platform: the builder's, as the image's on each native runner; both would
# build the other emulated.
target "hadron-reports" {
  inherits  = ["hadron"]
  target    = "reports"
  platforms = []
  tags      = []
  output    = ["type=local,dest=reports"]
}
