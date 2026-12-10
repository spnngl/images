# The vm layers (`--parser ini`): a unit, drop-in or .network file of
# kairos/*/sysroot/vm/ runs in VMs only (kairos/hadron/AGENTS.md, "One
# image for VMs and bare metal").
package kairos.units

import rego.v1

# The file's folder, absolute (conftest's data.conftest.file).
dir := concat("", [data.conftest.file.dir, "/"])

deny contains msg if {
	contains(dir, "/sysroot/vm/")
	not vm
	msg := "has no ConditionVirtualization=vm ([Match] Virtualization=vm for a .network) (kairos/hadron/AGENTS.md, \"Rules\", One image for VMs and bare metal)"
}

vm if input.Unit.ConditionVirtualization == "vm"

vm if input.Match.Virtualization == "vm"
