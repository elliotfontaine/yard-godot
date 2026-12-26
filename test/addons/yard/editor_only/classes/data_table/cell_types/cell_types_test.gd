# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Parsing, sort keys, filter keys and text produced by the cell types. Drawing and editors are
## left out: they need a canvas and editor nodes.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const CellType := Namespace.CellType
const ResourceCellType := Namespace.ResourceCellType
const PathCellType := Namespace.PathCellType
const CollectionCellType := Namespace.CollectionCellType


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


#region Collections

func test_array_text() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(CollectionCellType.get_sort_key([1, "a", null], column)).is_equal('[1, "a", null]')
	assert_that(CollectionCellType.get_filter_key([], column)).is_equal("[]")


func test_nested_collections_show_their_size() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(CollectionCellType.get_sort_key([[1, 2], { "a": 1 }], column)).is_equal(
		"[Array(2), Dict(1)]",
	)


func test_enum_array_shows_labels() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High")
	assert_that(CollectionCellType.get_sort_key([0, 1, 7], column)).is_equal("[Low, High, ?:7]")


func test_dictionary_text() -> void:
	var column := _column(TYPE_DICTIONARY)
	assert_that(CollectionCellType.get_sort_key({ &"potion": 3 }, column)).is_equal(
		'{ &"potion": 3 }',
	)


func test_dictionary_with_enum_keys_shows_labels() -> void:
	var column := _column(TYPE_DICTIONARY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High;4:")
	assert_that(CollectionCellType.get_sort_key({ 1: "x" }, column)).is_equal('{ High: "x" }')


func test_resource_array_shows_labels_and_empty_slots() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "24/17:Resource")
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(CollectionCellType.get_sort_key([potion, null], column)).is_equal(
		"[<potion.tres>, <empty>]",
	)


func test_collection_tooltip_is_indented() -> void:
	var column := _column(TYPE_ARRAY)
	assert_str(CollectionCellType.get_tooltip([1, [2]], column)).is_equal(
		"[\n    1,\n    [\n        2\n    ]\n]",
	)

#endregion


#region Paths

func test_file_filters_come_from_the_hint_string() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png, *.webp ; WebP Images,")
	assert_array(PathCellType.get_file_filters(column)) \
			.contains_exactly(["*.png", "*.webp ; WebP Images"])
	var unfiltered_column := _column(TYPE_STRING, PROPERTY_HINT_FILE)
	assert_array(PathCellType.get_file_filters(unfiltered_column)).is_empty()

#endregion


#region Resources

func test_resource_label_falls_back_to_the_file_name() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_str(ResourceCellType.get_label(potion)).is_equal("potion.tres")
	var named := Gradient.new()
	named.resource_name = "Sunset"
	assert_str(ResourceCellType.get_label(named)).is_equal("Sunset")
	assert_str(ResourceCellType.get_label(Gradient.new())).is_equal("Gradient")


func test_resource_keys() -> void:
	var column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Resource")
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(ResourceCellType.get_sort_key(potion, column)).is_equal("potion.tres")
	assert_that(ResourceCellType.get_filter_key(null, column)).is_equal("<empty>")

#endregion
