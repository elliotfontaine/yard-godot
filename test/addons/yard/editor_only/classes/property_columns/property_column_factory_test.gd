# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Columns that the factory creates for the properties of the entries.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
const CellType := Namespace.CellType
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

# Custom hints have no PropertyHint member.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint
# Not a PropertyHint member in Godot 4.4.
@warning_ignore("int_as_enum_without_match")
const INPUT_NAME_HINT := InputNameCellType.PROPERTY_HINT_INPUT_NAME as PropertyHint


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


## The class of the column, or the cell type it forwards to if it isn't ported yet.
func _get_handler(column: PropertyColumn) -> GDScript:
	return column.cell_type if column.get_script() == PropertyColumn else column.get_script()


func test_create_column_copies_the_property() -> void:
	var column := PropertyColumnFactory.create_column(
		{
			&"name": &"icon",
			&"type": TYPE_OBJECT,
			&"hint": PROPERTY_HINT_RESOURCE_TYPE,
			&"hint_string": "Texture2D",
			&"class_name": &"Texture2D",
			&"usage": PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_READ_ONLY,
		},
	)
	assert_str(column.id).is_equal("icon")
	assert_str(column.title).is_empty()
	assert_int(column.type).is_equal(TYPE_OBJECT)
	assert_int(column.property_hint).is_equal(PROPERTY_HINT_RESOURCE_TYPE)
	assert_str(column.hint_string).is_equal("Texture2D")
	assert_str(column.class_string).is_equal("Texture2D")
	assert_bool(column.read_only).is_true()
	assert_object(_get_handler(column)).is_same(ResourceCellType)
	var name_only := PropertyColumnFactory.create_column({ &"name": &"name" })
	assert_bool(name_only.read_only).is_false()
	assert_object(_get_handler(name_only)).is_same(CellType)


func test_create_column_picks_the_most_specific_cell_type() -> void:
	var expected_cell_types: Array[Array] = [
		[_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10"), RangeCellType],
		[_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,1"), RangeCellType],
		[_column(TYPE_BOOL), BooleanCellType],
		[_column(TYPE_COLOR), ColorCellType],
		[_column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D"), ResourceCellType],
		[_column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png"), PathCellType],
		[_column(TYPE_STRING, PROPERTY_HINT_DIR), PathCellType],
		[_column(TYPE_STRING_NAME, REGISTRY_HINT, "res://registry.tres"), RegistryEntryCellType],
		[_column(TYPE_STRING, REGISTRY_HINT, "res://registry.tres"), RegistryEntryCellType],
		[_column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High"), EnumCellType],
		[_column(TYPE_STRING, PROPERTY_HINT_ENUM, "red,green"), EnumCellType],
		[_column(TYPE_STRING_NAME, PROPERTY_HINT_ENUM_SUGGESTION, "a,b"), EnumCellType],
		[_column(TYPE_STRING, INPUT_NAME_HINT), InputNameCellType],
		[_column(TYPE_STRING_NAME, INPUT_NAME_HINT, "show_builtin"), InputNameCellType],
		[_column(TYPE_INT, PROPERTY_HINT_FLAGS, "A,B,C"), BitFlagsCellType],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_2D_PHYSICS), BitFlagsCellType],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_3D_RENDER), BitFlagsCellType],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_AVOIDANCE), BitFlagsCellType],
		[_column(TYPE_ARRAY), CollectionCellType],
		[_column(TYPE_PACKED_STRING_ARRAY), CollectionCellType],
		[_column(TYPE_DICTIONARY), CollectionCellType],
		[_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), MultilineColumn],
		[_column(TYPE_STRING_NAME), StringNameColumn],
		[_column(TYPE_STRING), StringColumn],
		[_column(TYPE_INT), NumberCellType],
		[_column(TYPE_FLOAT), NumberCellType],
		[_column(TYPE_VECTOR2), VectorCellType],
		[_column(TYPE_VECTOR4I), VectorCellType],
		[_column(TYPE_RECT2), VectorCellType],
		[_column(TYPE_RECT2I), VectorCellType],
		[_column(TYPE_QUATERNION), VectorCellType],
		[_column(TYPE_PLANE), VectorCellType],
		[_column(TYPE_AABB), VectorCellType],
		[_column(TYPE_TRANSFORM2D), MathCellType],
		[_column(TYPE_BASIS), MathCellType],
		[_column(TYPE_TRANSFORM3D), MathCellType],
		[_column(TYPE_PROJECTION), MathCellType],
		[_column(TYPE_OBJECT), CellType],
	]
	for expected: Array in expected_cell_types:
		var column: PropertyColumn = expected[0]
		assert_object(_get_handler(column)) \
				.append_failure_message("type %s, hint %d"
		% [type_string(column.type), column.property_hint]) \
				.is_same(expected[1])


func test_enum_suggestion_only_applies_to_strings() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_ENUM_SUGGESTION, "1,2")
	assert_object(_get_handler(column)).is_same(NumberCellType)


func test_input_name_only_applies_to_strings() -> void:
	var column := _column(TYPE_INT, INPUT_NAME_HINT)
	assert_object(_get_handler(column)).is_same(NumberCellType)
