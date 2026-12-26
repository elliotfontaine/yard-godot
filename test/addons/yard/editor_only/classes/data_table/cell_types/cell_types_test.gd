# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Parsing, sort keys, filter keys and text produced by the cell types. Drawing and editors are
## left out: they need a canvas and editor nodes.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const CellType := Namespace.CellType


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	var column := PropertyColumn.new(&"column", "Column", type)
	column.property_hint = hint
	column.hint_string = hint_string
	return column


#region CellType

func test_default_keys_are_the_value_as_text() -> void:
	var column := _column(TYPE_VECTOR2)
	assert_that(CellType.get_sort_key(Vector2(1, 2), column)).is_equal("(1.0, 2.0)")
	assert_that(CellType.get_filter_key(Vector2(1, 2), column)).is_equal("(1.0, 2.0)")
	assert_str(CellType.get_tooltip(Vector2(1, 2), column)).is_equal("Vector2(1, 2)")

#endregion
