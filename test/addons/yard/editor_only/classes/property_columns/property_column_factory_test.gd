# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Columns that the factory creates for the properties of the entries.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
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

# Custom hints have no PropertyHint member.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint
# Not a PropertyHint member in Godot 4.4.
@warning_ignore("int_as_enum_without_match")
const INPUT_NAME_HINT := InputNameColumn.PROPERTY_HINT_INPUT_NAME as PropertyHint


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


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
	assert_object(column.get_script()).is_same(ResourceColumn)
	var name_only := PropertyColumnFactory.create_column({ &"name": &"name" })
	assert_bool(name_only.read_only).is_false()
	assert_object(name_only.get_script()).is_same(PropertyColumn)


func test_the_file_and_the_script_of_a_resource_are_read_only() -> void:
	var resource: Resource = load("res://test/fixtures/items/potion.tres")
	var editable: Array[StringName] = []
	var read_only: Array[StringName] = []
	for property in resource.get_property_list():
		if property.usage & PROPERTY_USAGE_EDITOR:
			var column := PropertyColumnFactory.create_column(property)
			(read_only if column.read_only else editable).append(column.id)
	assert_array(read_only).contains_exactly_in_any_order([&"resource_path", &"script"])
	assert_array(editable).contains([&"resource_name", &"price"])


func test_create_column_picks_the_most_specific_class() -> void:
	var expected_classes: Array[Array] = [
		[_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10"), RangeColumn],
		[_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,1"), RangeColumn],
		[_column(TYPE_BOOL), BooleanColumn],
		[_column(TYPE_COLOR), ColorColumn],
		[_column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D"), ResourceColumn],
		[_column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png"), PathColumn],
		[_column(TYPE_STRING, PROPERTY_HINT_DIR), PathColumn],
		[_column(TYPE_STRING_NAME, REGISTRY_HINT, "res://registry.tres"), RegistryEntryColumn],
		[_column(TYPE_STRING, REGISTRY_HINT, "res://registry.tres"), RegistryEntryColumn],
		[_column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High"), EnumColumn],
		[_column(TYPE_STRING, PROPERTY_HINT_ENUM, "red,green"), EnumColumn],
		[_column(TYPE_STRING_NAME, PROPERTY_HINT_ENUM_SUGGESTION, "a,b"), EnumColumn],
		[_column(TYPE_STRING, INPUT_NAME_HINT), InputNameColumn],
		[_column(TYPE_STRING_NAME, INPUT_NAME_HINT, "show_builtin"), InputNameColumn],
		[_column(TYPE_INT, PROPERTY_HINT_FLAGS, "A,B,C"), BitFlagsColumn],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_2D_PHYSICS), BitFlagsColumn],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_3D_RENDER), BitFlagsColumn],
		[_column(TYPE_INT, PROPERTY_HINT_LAYERS_AVOIDANCE), BitFlagsColumn],
		[_column(TYPE_ARRAY), CollectionColumn],
		[_column(TYPE_PACKED_STRING_ARRAY), CollectionColumn],
		[_column(TYPE_DICTIONARY), CollectionColumn],
		[_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), MultilineColumn],
		[_column(TYPE_STRING_NAME), StringNameColumn],
		[_column(TYPE_STRING), StringColumn],
		[_column(TYPE_INT), NumberColumn],
		[_column(TYPE_FLOAT), NumberColumn],
		[_column(TYPE_VECTOR2), VectorColumn],
		[_column(TYPE_VECTOR4I), VectorColumn],
		[_column(TYPE_RECT2), VectorColumn],
		[_column(TYPE_RECT2I), VectorColumn],
		[_column(TYPE_QUATERNION), VectorColumn],
		[_column(TYPE_PLANE), VectorColumn],
		[_column(TYPE_AABB), VectorColumn],
		[_column(TYPE_TRANSFORM2D), MathColumn],
		[_column(TYPE_BASIS), MathColumn],
		[_column(TYPE_TRANSFORM3D), MathColumn],
		[_column(TYPE_PROJECTION), MathColumn],
		[_column(TYPE_OBJECT), PropertyColumn],
	]
	for expected: Array in expected_classes:
		var column: PropertyColumn = expected[0]
		var message := "type %s, hint %d" % [type_string(column.type), column.property_hint]
		assert_object(column.get_script()).append_failure_message(message).is_same(expected[1])


func test_enum_suggestion_only_applies_to_strings() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_ENUM_SUGGESTION, "1,2")
	assert_object(column.get_script()).is_same(NumberColumn)


func test_input_name_only_applies_to_strings() -> void:
	var column := _column(TYPE_INT, INPUT_NAME_HINT)
	assert_object(column.get_script()).is_same(NumberColumn)
