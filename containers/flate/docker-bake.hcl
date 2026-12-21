# flate: what to build and with which versions (containers/AGENTS.md).
# Tags: https://github.com/home-operations/flate/tags
target "flate" {
  name       = "flate-debian${debian}"
  context    = "containers/flate"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=home-operations/flate extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "0.8.2", checksum = "618e44b5785f81a16f64217f0323f0934d638580" },
    ]
  }
  args = merge(containerfile_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("flate", [base.version])
}
