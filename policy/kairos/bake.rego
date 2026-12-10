# Rules of the kairos images' resolved Bake definition
# (`docker buildx bake --print '*'` of every kairos/ Bake file).
package kairos.bake

import rego.v1

# Every target inherits target "kairos", whose label links its ghcr.io
# package to the repository.
deny contains msg if {
	some name, t in input.target
	object.get(t, ["labels", "org.opencontainers.image.source"], "") == ""
	msg := sprintf("target %s: no label org.opencontainers.image.source (kairos/AGENTS.md, \"Rules\", Bake)", [name])
}
