# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
const StringCellType := Namespace.StringCellType
const NumberCellType := Namespace.NumberCellType
const MathCellType := Namespace.MathCellType
const BooleanCellType := Namespace.BooleanCellType
const ColorCellType := Namespace.ColorCellType


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


func test_numeric_columns_are_right_aligned() -> void:
	assert_int(_column(TYPE_INT).alignment).is_equal(HORIZONTAL_ALIGNMENT_RIGHT)
	assert_int(_column(TYPE_FLOAT).alignment).is_equal(HORIZONTAL_ALIGNMENT_RIGHT)
	assert_int(_column(TYPE_STRING).alignment).is_equal(HORIZONTAL_ALIGNMENT_LEFT)
	var centered := PropertyColumn.new(&"name", "Name", TYPE_STRING, HORIZONTAL_ALIGNMENT_CENTER)
	assert_int(centered.alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)


func test_get_cached_computes_once() -> void:
	var column := _column(TYPE_STRING)
	var calls: Array[int] = [0]
	var compute := func() -> int:
		calls[0] += 1
		return 42
	assert_int(column.get_cached(&"answer", compute)).is_equal(42)
	assert_int(column.get_cached(&"answer", compute)).is_equal(42)
	assert_int(calls[0]).is_equal(1)


func test_get_editor_cell_type_falls_back_to_text_editors() -> void:
	assert_object(_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10").get_editor_cell_type()).is_same(
		NumberCellType,
	)
	assert_object(_column(TYPE_COLOR).get_editor_cell_type()).is_same(ColorCellType)
	assert_object(_column(TYPE_STRING).get_editor_cell_type()).is_same(StringCellType)
	assert_object(_column(TYPE_BOOL).get_editor_cell_type()).is_same(BooleanCellType)
	# Matrices have no text editor to fall back on: the inspector edits them.
	assert_object(_column(TYPE_TRANSFORM3D).get_editor_cell_type()).is_same(MathCellType)
	assert_bool(MathCellType.has_editor()).is_false()
