# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends RefCounted
## Creates the columns of the registry table, each of the class that suits the property it shows.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const StringColumn := Namespace.StringColumn
const StringNameColumn := Namespace.StringNameColumn
const MultilineColumn := Namespace.MultilineColumn
const NumberColumn := Namespace.NumberColumn
const VectorColumn := Namespace.VectorColumn
const MathColumn := Namespace.MathColumn
const BooleanColumn := Namespace.BooleanColumn
const RangeColumn := Namespace.RangeColumn
const ColorColumn := Namespace.ColorColumn
const ResourceColumn := Namespace.ResourceColumn
const PathColumn := Namespace.PathColumn
const EnumColumn := Namespace.EnumColumn
const InputNameColumn := Namespace.InputNameColumn
const BitFlagsColumn := Namespace.BitFlagsColumn
const RegistryEntryColumn := Namespace.RegistryEntryColumn
const CollectionColumn := Namespace.CollectionColumn

## The columns that can show a property, the most specific first. The first whose static
## [code]matches()[/code] accepts a PropertyColumn of the property is picked, else a PropertyColumn
## shows the property as text.
const PRIORITY_LIST: Array[GDScript] = [
	RangeColumn,
	BooleanColumn,
	ColorColumn,
	ResourceColumn,
	PathColumn,
	RegistryEntryColumn,
	EnumColumn,
	InputNameColumn,
	BitFlagsColumn,
	CollectionColumn,
	MultilineColumn,
	StringNameColumn,
	StringColumn,
	NumberColumn,
	VectorColumn,
	MathColumn,
]

# Changing them would cut a resource from its file, or reset its values.
const _READ_ONLY_PROPERTIES: Array[StringName] = [&"resource_path", &"script"]


## Returns a column that shows the property described by [param property], a dictionary like those
## of [method Object.get_property_list]. Its [code]name[/code] is the ID of the column, and its
## [code]type[/code], [code]hint[/code], [code]hint_string[/code], [code]class_name[/code] and
## [code]usage[/code] decide how the cells are drawn and edited. Only [code]name[/code] is required.
static func create_column(property: Dictionary) -> PropertyColumn:
	var column := _new_column(PropertyColumn, property)
	for column_script: GDScript in PRIORITY_LIST:
		if column_script.matches(column):
			return _new_column(column_script, property)
	return column


static func _new_column(column_script: GDScript, property: Dictionary) -> PropertyColumn:
	var id: StringName = property[&"name"]
	var type: Variant.Type = property.get(&"type", TYPE_NIL)
	var usage: int = property.get(&"usage", PROPERTY_USAGE_DEFAULT)
	var column: PropertyColumn = column_script.new(id, "", type)
	column.property_hint = property.get(&"hint", PROPERTY_HINT_NONE)
	column.hint_string = property.get(&"hint_string", "")
	column.class_string = property.get(&"class_name", "")
	column.read_only = usage & PROPERTY_USAGE_READ_ONLY != 0 or id in _READ_ONLY_PROPERTIES
	return column
