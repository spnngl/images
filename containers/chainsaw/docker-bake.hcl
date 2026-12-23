# chainsaw: what to build and with which versions (containers/AGENTS.md).
# Tags: https://github.com/kyverno/chainsaw/tags
target "chainsaw" {
  name       = "chainsaw-debian${debian}"
  context    = "containers/chainsaw"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=github-tags depName=kyverno/chainsaw extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "0.2.15", checksum = "e166f7755b0d6098476c5c6677082203c877bfef" },
    ]
  }
  args = merge(containerfile_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("chainsaw", [base.version])
}
