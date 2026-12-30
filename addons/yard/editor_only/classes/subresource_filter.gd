# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends Object
## Chooses the properties listed in the sub-resource tree, under the list of registries.
##
## This is the only place to change to list more of them, or fewer. A property left out can still
## be opened with "Show Sub-resources", in the menu of its column.


## Returns [code]true[/code] if the tree lists [param property], described as in
## [method Object.get_property_list]. [param subresources] are all the resources it holds at its
## level of the tree, at least one.
@warning_ignore("unused_parameter")
static func is_listed(property: Dictionary, subresources: Array[Resource]) -> bool:
	return subresources.any(_is_project_data)


# Unlike an asset (texture, scene, sound...), which has a file of its own and no script, and unlike
# the script of a resource, which may be built into it.
static func _is_project_data(subresource: Resource) -> bool:
	return (
		subresource is not Script
		and (subresource.get_script() != null or subresource.is_built_in())
	)
