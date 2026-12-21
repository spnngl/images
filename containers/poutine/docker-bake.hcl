# poutine: what to build and with which versions (containers/AGENTS.md).
# Tags: https://github.com/boostsecurityio/poutine/tags
target "poutine" {
  name       = "poutine-debian${debian}"
  context    = "containers/poutine"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=boostsecurityio/poutine extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "1.1.7", checksum = "5816b278bdf32f83d6d0983c7758808d02c48ad0" },
    ]
  }
  args = merge(containerfile_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("poutine", [base.version])
}
