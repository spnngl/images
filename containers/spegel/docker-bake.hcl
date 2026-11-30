# spegel: what to build and with which versions (containers/AGENTS.md).
# Releases: https://github.com/spegel-org/spegel/releases
target "spegel" {
  name       = "spegel-debian${debian}"
  context    = "containers/spegel"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=spegel-org/spegel extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "0.8.2", checksum = "2b9c450c78bbb51a89a4249572a3fa25de53adae" },
    ]
  }
  args = merge(containerfile_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("spegel", [base.version])
}
