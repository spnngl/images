package kairos.bake_test

import data.kairos.bake
import rego.v1

source := {"org.opencontainers.image.source": "https://github.com/spnngl/images"}

test_ok if {
	count(bake.deny) == 0 with input as {"target": {"hadron": {"labels": source}}}
}

test_no_source if {
	bake.deny["target hadron: no label org.opencontainers.image.source (kairos/AGENTS.md, \"Rules\", Bake)"] with input as {"target": {"hadron": {"labels": {}}}}
}
