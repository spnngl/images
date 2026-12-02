# Garage: what to build and with which versions (containers/AGENTS.md).
# Releases: https://git.deuxfleurs.fr/Deuxfleurs/garage/tags
target "garage" {
  name       = "garage-debian${debian}"
  context    = "containers/garage"
  dockerfile = "Containerfile"
  matrix = {
    debian = ["13"]
    base = [
      # renovate: datasource=forgejo-tags depName=Deuxfleurs/garage registryUrl=https://git.deuxfleurs.fr extractVersion=^v(?<version>\d+\.\d+\.\d+)$ depType=automerge
      { version = "2.6.0", checksum = "9a4a1a2bdb0641f859f4458ff1e19f00a378e25c" },
    ]
  }
  args = merge(apt_args(debian), {
    BASE_VERSION  = base.version
    BASE_CHECKSUM = base.checksum
  })
  tags = tags("garage", [base.version])
}
