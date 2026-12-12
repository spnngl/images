package kairos.containerfile_test

import data.kairos.containerfile
import rego.v1

c(cmd, value, stage) := {"Cmd": cmd, "Flags": [], "Value": value, "JSON": false, "Stage": stage}

ok := [
	c("arg", ["HADRON_VERSION"], 0),
	c("from", ["ghcr.io/kairos-io/hadron-fips:${HADRON_VERSION}", "AS", "system"], 0),
	c("arg", ["SOURCE_DATE_EPOCH=0"], 0),
	c("from", ["system", "AS", "image"], 1),
]

test_ok if {
	count(containerfile.deny) == 0 with input as ok
}

test_digest if {
	containerfile.deny["FROM ghcr.io/goss-org/goss:v0@sha256:00 has a digest (kairos/AGENTS.md, \"Rules\")"] with input as array.concat(ok, [c("from", ["ghcr.io/goss-org/goss:v0@sha256:00", "AS", "goss-bin"], 2)])
}

test_version_default if {
	containerfile.deny["ARG KAIROS_VERSION has a default (kairos/AGENTS.md, \"Rules\")"] with input as array.concat([c("arg", ["KAIROS_VERSION=v4"], 0)], ok)
}
