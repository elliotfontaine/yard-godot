# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The text that each property column copies, and what can be pasted in it.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
const InputNameColumn := Namespace.InputNameColumn

# These hints have no PropertyHint member, or not in Godot 4.4.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint
@warning_ignore("int_as_enum_without_match")
const INPUT_NAME_HINT := InputNameColumn.PROPERTY_HINT_INPUT_NAME as PropertyHint

const POTION_PATH := "res://test/fixtures/items/potion.tres"
const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


func _array_column(hint_string: String) -> PropertyColumn:
	return _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, hint_string)


## Checks the text that [param column] copies for [param value], and that it reads it back.
func _assert_round_trip(column: PropertyColumn, value: Variant, text: String) -> void:
	assert_bool(column._can_hold(value)) \
			.override_failure_message("The column should hold %s" % var_to_str(value)) \
			.is_true()
	assert_str(column._get_copied_text(value)).is_equal(text)
	var read_value: Variant = column._parse_text(text)
	assert_str(var_to_str(read_value)).is_equal(var_to_str(value))


func test_each_type_reads_its_own_text() -> void:
	_assert_round_trip(_column(TYPE_STRING), "a\tb ", "a\tb ")
	_assert_round_trip(_column(TYPE_STRING_NAME), &"axe", "axe")
	_assert_round_trip(_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), "a\nb", "a\nb")
	_assert_round_trip(_column(TYPE_INT), 42, "42")
	_assert_round_trip(_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5"), 2.5, "2.5")
	_assert_round_trip(
		_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees"),
		deg_to_rad(45.5),
		"45.5",
	)
	_assert_round_trip(_column(TYPE_BOOL), true, "true")
	_assert_round_trip(_column(TYPE_BOOL), false, "false")
	_assert_round_trip(_column(TYPE_INT, PROPERTY_HINT_FLAGS, "Fire,Ice"), 3, "3")
	_assert_round_trip(_column(TYPE_COLOR), Color("#ff800040"), "#ff800040")
	_assert_round_trip(_column(TYPE_VECTOR2), Vector2(1.5, -2.0), "Vector2(1.5, -2)")
	_assert_round_trip(_column(TYPE_RECT2I), Rect2i(1, 2, 3, 4), "Rect2i(1, 2, 3, 4)")
	_assert_round_trip(
		_column(TYPE_TRANSFORM2D),
		Transform2D.IDENTITY,
		"Transform2D(1, 0, 0, 1, 0, 0)",
	)
	_assert_round_trip(_column(TYPE_NODE_PATH), ^"Player/Camera", "NodePath(\"Player/Camera\")")


func test_choices_read_their_own_text() -> void:
	var rarity := _column(TYPE_INT, PROPERTY_HINT_ENUM, "Common,Rare:5")
	_assert_round_trip(rarity, 5, "Rare")
	_assert_round_trip(_column(TYPE_STRING, PROPERTY_HINT_ENUM, "Axe,Bow"), "Bow", "Bow")
	var suggestions := _column(TYPE_STRING_NAME, PROPERTY_HINT_ENUM_SUGGESTION, "Axe,Bow")
	_assert_round_trip(suggestions, &"Cane", "Cane")
	_assert_round_trip(suggestions, &"", "")
	var action := _column(TYPE_STRING_NAME, INPUT_NAME_HINT, "show_builtin")
	_assert_round_trip(action, &"ui_accept", "ui_accept")
	var entry := _column(TYPE_STRING_NAME, REGISTRY_HINT, Fixtures.SHOP_REGISTRY_PATH)
	_assert_round_trip(entry, &"sword", "sword")


func test_collections_read_their_own_text_and_keep_the_type_of_their_elements() -> void:
	var potion: YardTestItem = load(Fixtures.POTION_UID)
	var numbers: Array[int] = [1, 2]
	_assert_round_trip(_array_column("2:"), numbers, "Array[int]([1, 2])")
	var items: Array[YardTestItem] = [potion, null]
	_assert_round_trip(_array_column("24/17:YardTestItem"), items, var_to_str(items))
	var stocks: Dictionary[StringName, int] = { &"axe": 3 }
	_assert_round_trip(
		_column(TYPE_DICTIONARY, PROPERTY_HINT_TYPE_STRING, "21:;2:"),
		stocks,
		var_to_str(stocks),
	)
	_assert_round_trip(
		_column(TYPE_ARRAY),
		[1, "a\nb", { "c": 2.5 }],
		var_to_str([1, "a\nb", { "c": 2.5 }]),
	)
	_assert_round_trip(
		_column(TYPE_PACKED_STRING_ARRAY),
		PackedStringArray(["a", "b"]),
		"PackedStringArray(\"a\", \"b\")",
	)


func test_resources_and_files_are_copied_as_their_path() -> void:
	var potion: YardTestItem = load(Fixtures.POTION_UID)
	var item_column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "YardTestItem")
	_assert_round_trip(item_column, potion, POTION_PATH)
	assert_object(item_column._parse_text(Fixtures.POTION_UID)).is_same(potion)

	var file_column := _column(TYPE_STRING, PROPERTY_HINT_FILE, "*.TRES")
	_assert_round_trip(file_column, str(Fixtures.POTION_UID), POTION_PATH)
	assert_that(file_column._parse_text(Fixtures.POTION_UID)).is_equal(str(Fixtures.POTION_UID))
	var folder_column := _column(TYPE_STRING, PROPERTY_HINT_DIR)
	_assert_round_trip(folder_column, Fixtures.ITEMS_DIR + "/", Fixtures.ITEMS_DIR + "/")
	assert_that(folder_column._parse_text(Fixtures.ITEMS_DIR)).is_equal(Fixtures.ITEMS_DIR + "/")


@warning_ignore("unused_parameter")
func test_numbers_without_a_step_read_their_own_text(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_assert_round_trip(_column(TYPE_FLOAT), 2.718, "2.718")
	_assert_round_trip(_column(TYPE_FLOAT), -3.0, "-3.0")


func test_values_of_another_type_cant_be_held() -> void:
	assert_bool(_column(TYPE_INT)._can_hold(1.0)).is_false()
	assert_bool(_column(TYPE_STRING)._can_hold(1)).is_false()
	assert_bool(_column(TYPE_STRING_NAME)._can_hold(null)).is_false()
	assert_bool(_column(TYPE_BOOL)._can_hold(1)).is_false()
	assert_bool(_column(TYPE_VECTOR2)._can_hold(Vector2i.ONE)).is_false()
	assert_bool(_column(TYPE_INT, PROPERTY_HINT_ENUM, "A,B")._can_hold("A")).is_false()
	assert_bool(_column(TYPE_INT, PROPERTY_HINT_ENUM, "A,B")._can_hold(1.0)).is_false()
	var names: Array[String] = ["hall"]
	assert_bool(_array_column("24/17:YardTestRoom")._can_hold(names)).is_false()
	assert_bool(_array_column("4:")._can_hold(names)).is_true()
	assert_bool(_column(TYPE_ARRAY)._can_hold(names)).is_true()
	var potion: Resource = load(Fixtures.POTION_UID)
	var weapon_column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "YardTestWeapon")
	assert_bool(weapon_column._can_hold(potion)).is_false()
	assert_bool(weapon_column._can_hold(null)).is_true()
	assert_that(weapon_column._parse_text(POTION_PATH)).is_null()


func test_values_converted_without_loss_can_be_held() -> void:
	assert_bool(_column(TYPE_FLOAT)._can_hold(250)).is_true()
	var percent := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,100,0.5")
	assert_bool(percent._can_hold(100)).is_true()
	assert_bool(percent._can_hold(250)).is_false()
	for text: Variant in ["Axe", &"Axe"]:
		for type: Variant.Type in [TYPE_STRING, TYPE_STRING_NAME]:
			assert_bool(_column(type)._can_hold(text)).is_true()
			assert_bool(_column(type, PROPERTY_HINT_ENUM, "Axe,Bow")._can_hold(text)).is_true()
			assert_bool(_column(type, PROPERTY_HINT_ENUM, "Bow")._can_hold(text)).is_false()
	var file_column := _column(TYPE_STRING, PROPERTY_HINT_FILE, "*.tres")
	assert_bool(file_column._can_hold(&"")).is_true()
	assert_bool(file_column._can_hold(StringName(file_column._parse_text(POTION_PATH)))).is_true()
	assert_bool(file_column._can_hold(&"Axe")).is_false()


func test_unique_values_cant_come_from_another_cell() -> void:
	for hint: PropertyHint in [PROPERTY_HINT_NONE, PROPERTY_HINT_FILE]:
		var column := _column(TYPE_STRING, hint)
		column.has_unique_values = true
		assert_bool(column._can_hold("")).is_false()
		assert_that(column._parse_text(POTION_PATH)).is_not_null()


func test_an_int_pasted_in_a_column_in_degrees_is_an_angle_in_degrees() -> void:
	var angle := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees")
	assert_bool(angle._can_hold(3)).is_false()
	assert_float(angle._parse_text("3")).is_equal_approx(deg_to_rad(3.0), 0.0001)


func test_values_out_of_the_hint_cant_be_held() -> void:
	var percent := _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100")
	assert_bool(percent._can_hold(100)).is_true()
	assert_bool(percent._can_hold(250)).is_false()
	assert_bool(percent._can_hold(-1)).is_false()
	percent = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,1,or_greater,or_less")
	assert_bool(percent._can_hold(250)).is_true()
	assert_bool(percent._can_hold(-1)).is_true()
	assert_bool(_column(TYPE_INT, PROPERTY_HINT_ENUM, "A,B")._can_hold(2)).is_false()
	assert_bool(_column(TYPE_STRING, PROPERTY_HINT_ENUM, "A,B")._can_hold("C")).is_false()
	var entry := _column(TYPE_STRING, REGISTRY_HINT, Fixtures.SHOP_REGISTRY_PATH)
	assert_bool(entry._can_hold("shield")).is_false()
	var image_column := _column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png")
	assert_bool(image_column._can_hold(str(Fixtures.POTION_UID))).is_false()
	assert_bool(image_column._can_hold("")).is_true()


func test_numbers_are_read_as_if_they_were_typed() -> void:
	assert_that(_column(TYPE_INT)._parse_text("1.9")).is_equal(2)
	assert_that(_column(TYPE_INT)._parse_text("1,5")).is_null()
	assert_that(_column(TYPE_INT)._parse_text("")).is_null()
	assert_that(_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100")._parse_text("250")).is_equal(100)


func test_booleans_are_read_as_spreadsheets_write_them() -> void:
	var column := _column(TYPE_BOOL)
	for text: String in ["true", "TRUE", "1"]:
		assert_that(column._parse_text(text)).is_equal(true)
	for text: String in ["false", "FALSE", "0"]:
		assert_that(column._parse_text(text)).is_equal(false)
	for text: String in ["", "yes", "2"]:
		assert_that(column._parse_text(text)).is_null()


func test_choices_are_read_by_name_or_by_value() -> void:
	var rarity := _column(TYPE_INT, PROPERTY_HINT_ENUM, "Common,Rare:5,10:7")
	assert_that(rarity._parse_text("Common")).is_equal(0)
	assert_that(rarity._parse_text("5")).is_equal(5)
	assert_that(rarity._parse_text("10")).is_equal(7)
	for text: String in ["Epic", "3", "", "rare"]:
		assert_that(rarity._parse_text(text)).is_null()
	assert_str(rarity._get_copied_text(3)).is_equal("3")
	assert_that(_column(TYPE_STRING, PROPERTY_HINT_ENUM, "A,B")._parse_text("C")).is_null()
	var flags := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "Fire,Ice")
	assert_that(flags._parse_text("1.5")).is_null()
	assert_that(flags._parse_text("Fire")).is_null()


func test_colors_are_read_from_their_code() -> void:
	var column := _column(TYPE_COLOR)
	assert_that(column._parse_text("f80")).is_equal(Color("#ff8800"))
	assert_that(column._parse_text("#FF8000")).is_equal(Color("#ff8000"))
	assert_that(column._parse_text("red")).is_null()
	assert_that(column._parse_text("")).is_null()


func test_a_color_without_alpha_is_always_opaque() -> void:
	var column := _column(TYPE_COLOR, PROPERTY_HINT_COLOR_NO_ALPHA)
	assert_bool(column._can_hold(Color("#ff800040"))).is_false()
	assert_bool(column._can_hold(Color("#ff8000"))).is_true()
	assert_that(column._parse_text("#ff800040")).is_equal(Color("#ff8000"))


func test_paths_that_lead_nowhere_are_refused() -> void:
	var item_column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "YardTestItem")
	var file_column := _column(TYPE_STRING, PROPERTY_HINT_FILE)
	for text: String in [
		"",
		"potion",
		"res://test/missing.tres",
		"uid://yardtestnone",
		"potion.tres",
	]:
		assert_that(item_column._parse_text(text)).is_null()
		assert_that(file_column._parse_text(text)).is_null()
	var folder_column := _column(TYPE_STRING, PROPERTY_HINT_DIR)
	for text: String in ["", "res://missing", POTION_PATH]:
		assert_that(folder_column._parse_text(text)).is_null()
	assert_that(_column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png")._parse_text(POTION_PATH)).is_null()


func test_a_built_in_resource_has_a_text_that_cant_be_read_back() -> void:
	var column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Gradient")
	assert_bool(column._can_hold(Gradient.new())).is_true()
	assert_str(column._get_copied_text(Gradient.new())).is_equal("Gradient")
	assert_that(column._parse_text("Gradient")).is_null()
	var crypt: Resource = load(Fixtures.CRYPT_UID)
	var fog: Gradient = crypt.get(&"fog")
	assert_str(fog.resource_path).contains("::")
	assert_str(column._get_copied_text(fog)).is_equal("Gradient")
	assert_that(column._parse_text(fog.resource_path)).is_null()


func test_a_text_that_describes_an_object_is_never_read() -> void:
	var column := _column(TYPE_ARRAY)
	for text: String in [
		"[Object(Resource,\"resource_name\":\"x\")]",
		"[Object (Resource)]",
		"[1, [Object;comment\n(Resource)]]",
	]:
		assert_that(column._parse_text(text)).is_null()
	assert_that(column._parse_text("[\"Main Objective\"]")).is_equal(["Main Objective"])
	for text: String in ["", "abc", "{", "1", "{ }"]:
		assert_that(column._parse_text(text)).is_null()


func test_an_untyped_array_is_judged_by_its_elements() -> void:
	var column := _array_column("2:")
	assert_that(column._parse_text("[1, 2]")).is_equal([1, 2])
	assert_that(column._parse_text("[1, \"a\"]")).is_null()
	assert_bool(column._can_hold([1, 2.5])).is_false()
	assert_bool(column._can_hold([])).is_true()
	assert_that(column._parse_text("Array[String]([])")).is_null()
