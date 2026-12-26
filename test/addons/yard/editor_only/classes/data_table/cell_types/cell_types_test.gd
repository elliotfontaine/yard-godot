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
const EnumCellType := Namespace.EnumCellType
const InputNameCellType := Namespace.InputNameCellType
const BitFlagsCellType := Namespace.BitFlagsCellType
const RegistryEntryCellType := Namespace.RegistryEntryCellType
const CollectionCellType := Namespace.CollectionCellType
const RegistryIO := Namespace.RegistryIO

# Custom hints have no PropertyHint member.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint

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


#region Enum and bit flags

func test_parse_enum_hint_string() -> void:
	assert_dict(EnumCellType.parse_enum_hint_string("A,B,C")).is_equal({ 0: "A", 1: "B", 2: "C" })
	assert_dict(EnumCellType.parse_enum_hint_string("A,B:4,C")).is_equal({ 0: "A", 4: "B", 5: "C" })
	assert_dict(EnumCellType.parse_enum_hint_string("Low:-1,High")) \
			.is_equal({ -1: "Low", 0: "High" })
	assert_dict(EnumCellType.parse_enum_hint_string("")).is_empty()


func test_numeric_enum_choices() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High:5")
	assert_dict(EnumCellType._get_choices(column)).is_equal({ 0: "Low", 5: "High" })
	assert_that(EnumCellType.get_sort_key(5, column)).is_equal(5.0)


func test_string_enum_choices() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_ENUM, "red,green")
	assert_dict(EnumCellType._get_choices(column)).is_equal({ "red": "red", "green": "green" })
	assert_that(EnumCellType.get_sort_key("red", column)).is_equal("red")


func test_input_actions_list_project_actions_before_builtin_ones() -> void:
	const SETTING := "input/yard_test_action"
	ProjectSettings.set_setting(SETTING, { "deadzone": 0.2, "events": [] })
	ProjectSettings.set_setting(SETTING + ".macos", { "deadzone": 0.2, "events": [] })

	var actions := InputNameCellType.get_input_actions(false)
	var actions_with_builtin := InputNameCellType.get_input_actions(true)

	ProjectSettings.set_setting(SETTING, null)
	ProjectSettings.set_setting(SETTING + ".macos", null)
	assert_array(actions).contains(["yard_test_action"]).not_contains(["ui_accept"])
	assert_array(actions).not_contains(["yard_test_action.macos"])
	assert_array(actions_with_builtin).contains(["yard_test_action", "ui_accept"])
	assert_int(actions_with_builtin.find("yard_test_action")) \
			.is_less(actions_with_builtin.find("ui_accept"))


func test_bit_flags_implicit_values_follow_item_position() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "A,B,C:8")
	assert_dict(BitFlagsCellType._get_flags(column)).is_equal({ 1: "A", 2: "B", 8: "C" })


func test_bit_flags_filter_key_lists_the_set_flags() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "Fire,Water,Earth")
	assert_that(BitFlagsCellType.get_filter_key(5, column)).is_equal("Fire Earth")
	assert_that(BitFlagsCellType.get_filter_key(0, column)).is_equal("")
	assert_that(BitFlagsCellType.get_sort_key(5, column)).is_equal("5")


func test_bit_flags_composite_flag_needs_all_its_bits() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "A:1,B:2,AB:3,C:4")
	assert_that(BitFlagsCellType.get_filter_key(1, column)).is_equal("A")
	assert_that(BitFlagsCellType.get_filter_key(3, column)).is_equal("A B AB")
	assert_that(BitFlagsCellType.get_filter_key(6, column)).is_equal("B C")


func test_bit_flags_zero_flag_is_never_set() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "NONE:0,A:1")
	assert_that(BitFlagsCellType.get_filter_key(0, column)).is_equal("")
	assert_that(BitFlagsCellType.get_filter_key(1, column)).is_equal("A")


func test_layers_go_by_their_project_settings_names() -> void:
	const SETTING := "layer_names/2d_physics/layer_%d"
	var previous_names: Array[String] = [
		ProjectSettings.get_setting(SETTING % 1),
		ProjectSettings.get_setting(SETTING % 3),
	]
	ProjectSettings.set_setting(SETTING % 1, "World")
	ProjectSettings.set_setting(SETTING % 3, "Enemies")
	# The column caches its flags: they keep the names after the settings are restored.
	var column := _column(TYPE_INT, PROPERTY_HINT_LAYERS_2D_PHYSICS)
	var flags := BitFlagsCellType._get_flags(column)
	ProjectSettings.set_setting(SETTING % 1, previous_names[0])
	ProjectSettings.set_setting(SETTING % 3, previous_names[1])

	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1]).is_equal("World")
	assert_str(flags[1 << 2]).is_equal("Enemies")
	assert_that(BitFlagsCellType.get_filter_key(0b101, column)).is_equal("World Enemies")


func test_layers_without_a_name_go_by_their_number() -> void:
	var flags := BitFlagsCellType._get_flags(_column(TYPE_INT, PROPERTY_HINT_LAYERS_AVOIDANCE))
	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1 << 31]).is_equal(CellType.editor_tr("Layer %d") % 32)


func test_render_layers_stop_at_twenty() -> void:
	var flags := BitFlagsCellType._get_flags(_column(TYPE_INT, PROPERTY_HINT_LAYERS_3D_RENDER))
	assert_array(flags.keys()).has_size(20).contains([1 << 19]).not_contains([1 << 20])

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


#region Resources and registry entries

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


func test_registry_entry_choices_follow_the_sort_option() -> void:
	var custom_hint := RegistryIO.CustomHint.parse("%s,sort=-price" % Fixtures.SHOP_REGISTRY_PATH)
	assert_array(RegistryEntryCellType._get_registry_choices(custom_hint).keys()).is_equal(
		["elixir", "sword", "potion"],
	)


func test_registry_entry_tooltip_names_the_registry() -> void:
	var column := _column(TYPE_STRING_NAME, REGISTRY_HINT, Fixtures.SHOP_REGISTRY_PATH)
	assert_str(RegistryEntryCellType.get_tooltip(&"potion", column)).is_equal(
		'Registry: shop.tres\n&"potion"',
	)

#endregion
