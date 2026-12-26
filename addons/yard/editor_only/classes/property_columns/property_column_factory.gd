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
const NumberCellType := Namespace.NumberCellType
const VectorCellType := Namespace.VectorCellType
const MathCellType := Namespace.MathCellType
const BooleanCellType := Namespace.BooleanCellType
const RangeCellType := Namespace.RangeCellType
const ColorCellType := Namespace.ColorCellType
const ResourceCellType := Namespace.ResourceCellType
const PathCellType := Namespace.PathCellType
const EnumCellType := Namespace.EnumCellType
const InputNameCellType := Namespace.InputNameCellType
const BitFlagsCellType := Namespace.BitFlagsCellType
const RegistryEntryCellType := Namespace.RegistryEntryCellType
const CollectionCellType := Namespace.CollectionCellType

## The columns that can show a property, the most specific first. The first that matches the
## property is picked. The cell types that aren't ported yet stand for a PropertyColumn that
## forwards to them.
const PRIORITY_LIST: Array[GDScript] = [
	RangeCellType,
	BooleanCellType,
	ColorCellType,
	ResourceCellType,
	PathCellType,
	RegistryEntryCellType,
	EnumCellType,
	InputNameCellType,
	BitFlagsCellType,
	CollectionCellType,
	MultilineColumn,
	StringNameColumn,
	StringColumn,
	NumberCellType,
	VectorCellType,
	MathCellType,
]


## Returns a column that shows the property described by [param property], a dictionary like those
## of [method Object.get_property_list]. Its [code]name[/code] is the ID of the column, and its
## [code]type[/code], [code]hint[/code], [code]hint_string[/code], [code]class_name[/code] and
## [code]usage[/code] decide how the cells are drawn and edited. Only [code]name[/code] is required.
static func create_column(property: Dictionary) -> PropertyColumn:
	var column := _new_column(PropertyColumn, property)
	for column_script: GDScript in PRIORITY_LIST:
		if not column_script.matches(column):
			continue
		if _is_column_script(column_script):
			return _new_column(column_script, property)
		column.cell_type = column_script
		return column
	return column


static func _new_column(column_script: GDScript, property: Dictionary) -> PropertyColumn:
	var id: StringName = property[&"name"]
	var type: Variant.Type = property.get(&"type", TYPE_NIL)
	var usage: int = property.get(&"usage", PROPERTY_USAGE_DEFAULT)
	var column: PropertyColumn = column_script.new(id, "", type)
	column.property_hint = property.get(&"hint", PROPERTY_HINT_NONE)
	column.hint_string = property.get(&"hint_string", "")
	column.class_string = property.get(&"class_name", "")
	column.read_only = usage & PROPERTY_USAGE_READ_ONLY != 0
	return column


static func _is_column_script(column_script: Script) -> bool:
	while column_script:
		if column_script == PropertyColumn:
			return true
		column_script = column_script.get_base_script()
	return false
