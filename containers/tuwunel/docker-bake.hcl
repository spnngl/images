# Tuwunel: what to build and with which versions (containers/AGENTS.md).
# Releases: https://github.com/matrix-construct/tuwunel/tags
target "tuwunel" {
  name       = "tuwunel-debian${debian}"
  context    = "containers/tuwunel"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=matrix-construct/tuwunel extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "2.1.0", checksum = "4b0d90d9743e3f084815b37dcd986bb7efcea1fd" },
    ]
  }
  args = merge(apt_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("tuwunel", [base.version])
}
