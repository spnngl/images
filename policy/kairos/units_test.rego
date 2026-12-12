package kairos.units_test

import data.kairos.units
import rego.v1

vm := {"dir": "/w/kairos/hadron/sysroot/vm/usr/lib/systemd/network", "name": "99-vm-dhcp.network"}

msg := "has no ConditionVirtualization=vm ([Match] Virtualization=vm for a .network) (kairos/hadron/AGENTS.md, \"Rules\", One image for VMs and bare metal)"

test_vm_unit if {
	count(units.deny) == 0 with input as {"Unit": {"ConditionVirtualization": "vm"}} with data.conftest.file as vm
}

test_vm_network if {
	count(units.deny) == 0 with input as {"Match": {"Virtualization": "vm"}} with data.conftest.file as vm
}

test_vm_missing if {
	units.deny[msg] with input as {"Match": {"Type": "ether"}} with data.conftest.file as vm
}
