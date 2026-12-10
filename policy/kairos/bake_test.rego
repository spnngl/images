package kairos.bake_test

import data.kairos.bake
import rego.v1

source := {"org.opencontainers.image.source": "https://github.com/spnngl/images"}

ok := {"target": {
	"hadron": {"tags": ["ghcr.io/spnngl/images/hadron:v1"], "labels": source},
	"hadron-reports": {"tags": [], "labels": source},
}}

with_target(t) := object.union(ok, {"target": {"bad": t}})

test_ok if {
	count(bake.deny) == 0 with input as ok
}

test_other_registry if {
	bake.deny["target bad: tag docker.io/loladelannoy/bad:1 is not in ghcr.io/spnngl/images/ (kairos/docker-bake.hcl, tags())"] with input as with_target({"tags": ["docker.io/loladelannoy/bad:1"], "labels": source})
}

test_tag_in_two_targets if {
	bake.deny["targets bad and hadron both push ghcr.io/spnngl/images/hadron:v1 (kairos/docker-bake.hcl, tags())"] with input as with_target({"tags": ["ghcr.io/spnngl/images/hadron:v1"], "labels": source})
}

test_no_source if {
	bake.deny["target hadron: no label org.opencontainers.image.source (kairos/AGENTS.md, \"Rules\", Bake)"] with input as {"target": {"hadron": {"labels": {}}}}
}
