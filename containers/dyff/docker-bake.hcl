# dyff: what to build and with which versions (containers/AGENTS.md).
# Tags: https://github.com/homeport/dyff/tags
target "dyff" {
  name       = "dyff-debian${debian}"
  context    = "containers/dyff"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=homeport/dyff extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "1.12.0", checksum = "ea5d770b575967f1bc21eefcae08712d8f755e04" },
    ]
  }
  args = merge(containerfile_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("dyff", [base.version])
}
