# What every kairos image uses, with line() of the root docker-bake.hcl. Build
# and update rules: kairos/AGENTS.md. Every version is written once, behind a
# `# renovate:` comment (.github/AGENTS.md, "Bake workflows").

# What every kairos image is: the label links the ghcr.io package to this
# repository.
target "kairos" {
  labels = {
    "org.opencontainers.image.source" = "https://github.com/spnngl/images"
  }
}
