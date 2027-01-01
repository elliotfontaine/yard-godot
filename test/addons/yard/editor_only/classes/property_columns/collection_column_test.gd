# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Collection columns: arrays and dictionaries on one line, and their indented tooltip.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const CollectionColumn := Namespace.CollectionColumn


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> CollectionColumn:
	var column := CollectionColumn.new(&"column", "", type)
	column.property_hint = hint
	column.hint_string = hint_string
	return column


func test_array_text() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(column._get_sort_key([1, "a", null])).is_equal('[1, "a", null]')
	assert_str(column._get_filter_text([])).is_equal("[]")


func test_nested_collections_show_their_size() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(column._get_sort_key([[1, 2], { "a": 1 }])).is_equal("[Array(2), Dict(1)]")


func test_enum_array_shows_labels() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High")
	assert_that(column._get_sort_key([0, 1, 7])).is_equal("[Low, High, ?:7]")


func test_dictionary_text() -> void:
	var column := _column(TYPE_DICTIONARY)
	assert_that(column._get_sort_key({ &"potion": 3 })).is_equal('{ &"potion": 3 }')


func test_dictionary_with_enum_keys_shows_labels() -> void:
	var column := _column(TYPE_DICTIONARY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High;4:")
	assert_that(column._get_sort_key({ 1: "x" })).is_equal('{ High: "x" }')


func test_resource_array_shows_labels_and_empty_slots() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "24/17:Resource")
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(column._get_sort_key([potion, null])).is_equal("[<potion.tres>, <empty>]")


func test_collection_tooltip_is_indented() -> void:
	var column := _column(TYPE_ARRAY)
	assert_str(column._get_tooltip(&"row", [1, [2]])).is_equal(
		"[\n    1,\n    [\n        2\n    ]\n]",
	)


func test_inline_summary_is_short() -> void:
	assert_str(CollectionColumn.get_inline_summary("a")).is_equal('"a"')
	assert_str(CollectionColumn.get_inline_summary({ "a": [1, 2] })).is_equal('{ "a": Array(2) }')
	assert_str(CollectionColumn.get_inline_summary(PackedInt32Array(range(12)))).is_equal(
		"[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, … (+2)]",
	)


func test_collections_have_no_editor() -> void:
	assert_bool(_column(TYPE_ARRAY).has_editor()).is_false()
