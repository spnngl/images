# Rules of the kairos images' resolved Bake definition
# (`docker buildx bake --print '*'` of every kairos/ Bake file).
package kairos.bake

import rego.v1

ghcr := "ghcr.io/spnngl/images/"

# tags() (kairos/docker-bake.hcl) names ghcr.io alone, as the bootc
# images'.
deny contains msg if {
	some name, t in input.target
	some tag in object.get(t, "tags", [])
	not startswith(tag, ghcr)
	msg := sprintf("target %s: tag %s is not in %s (kairos/docker-bake.hcl, tags())", [name, tag, ghcr])
}

deny contains msg if {
	some a, ta in input.target
	some b, tb in input.target
	a < b
	some tag in object.get(ta, "tags", [])
	tag in object.get(tb, "tags", [])
	msg := sprintf("targets %s and %s both push %s (kairos/docker-bake.hcl, tags())", [a, b, tag])
}

# Every target inherits target "kairos", whose label links its ghcr.io
# package to the repository.
deny contains msg if {
	some name, t in input.target
	object.get(t, ["labels", "org.opencontainers.image.source"], "") == ""
	msg := sprintf("target %s: no label org.opencontainers.image.source (kairos/AGENTS.md, \"Rules\", Bake)", [name])
}
