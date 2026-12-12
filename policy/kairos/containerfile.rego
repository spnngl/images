# Rules of every kairos/*/Containerfile (kairos/AGENTS.md).
package kairos.containerfile

import data.lib.dockerfile
import rego.v1

cmds := dockerfile.instructions(input)

# A base follows its tag: the rebuild takes the base's fixes.
deny contains msg if {
	some c in cmds
	c.Cmd == "from"
	contains(c.Value[0], "@")
	msg := sprintf("FROM %s has a digest (kairos/AGENTS.md, \"Rules\")", [c.Value[0]])
}

# Bake sets every version: a default would be a second one to keep in
# sync.
deny contains msg if {
	some c in cmds
	c.Cmd == "arg"
	some name in dockerfile.arg_defaults(c)
	endswith(name, "_VERSION")
	msg := sprintf("ARG %s has a default (kairos/AGENTS.md, \"Rules\")", [name])
}
