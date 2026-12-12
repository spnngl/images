# What every kairos image uses, with line() of the root docker-bake.hcl. Build
# and update rules: kairos/AGENTS.md. Every version is written once, behind a
# `# renovate:` comment (.github/AGENTS.md, "Bake workflows").

# Appended to every tag: for a test run that pushes without moving the
# tags nodes follow. Empty otherwise.
variable "TAG_SUFFIX" {
  default = ""
}

# ghcr.io alone, as the bootc images' (bootc/docker-bake.hcl). A tag is
# what build-kairos.yml's bake-discover lists: a target without one is
# never built by CI.
function "tags" {
  params = [name, versions]
  result = [for v in versions : "ghcr.io/spnngl/images/${name}:${v}${TAG_SUFFIX}"]
}

# What every kairos image is: the label links the ghcr.io package to this
# repository.
target "kairos" {
  labels = {
    "org.opencontainers.image.source" = "https://github.com/spnngl/images"
  }
}
