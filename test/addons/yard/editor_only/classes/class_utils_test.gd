# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const ClassUtils := Namespace.ClassUtils

const ItemScript := preload("res://test/fixtures/scripts/yard_test_item.gd")
const WeaponScript := preload("res://test/fixtures/scripts/yard_test_weapon.gd")
const TrinketScript := preload("res://test/fixtures/scripts/unnamed_trinket.gd")
const NodeScript := preload("res://test/fixtures/scripts/unnamed_node.gd")


## Chooses the default value of a property itself.
class RevertedResource extends Resource:
	func _property_can_revert(property: StringName) -> bool:
		return property == &"price"


	func _property_get_revert(_property: StringName) -> Variant:
		return 7


func test_get_inheritance_list_of_a_native_class() -> void:
	assert_array(ClassUtils.get_inheritance_list("Resource")).is_equal(["RefCounted", "Object"])
	assert_array(ClassUtils.get_inheritance_list("Resource", true)).is_equal(
		["Resource", "RefCounted", "Object"],
	)


func test_get_inheritance_list_of_a_named_script() -> void:
	assert_array(ClassUtils.get_inheritance_list("YardTestWeapon", true)).is_equal(
		["YardTestWeapon", "YardTestItem", "Resource", "RefCounted", "Object"],
	)
	assert_array(ClassUtils.get_inheritance_list(WeaponScript)).is_equal(
		["YardTestItem", "Resource", "RefCounted", "Object"],
	)


func test_get_inheritance_list_of_an_unnamed_script_starts_at_its_native_base() -> void:
	assert_array(ClassUtils.get_inheritance_list(TrinketScript)).is_equal(
		["Resource", "RefCounted", "Object"],
	)
	assert_array(ClassUtils.get_inheritance_list(NodeScript)).is_equal(["Node", "Object"])


func test_get_script_inheritance_list() -> void:
	assert_array(ClassUtils.get_script_inheritance_list(WeaponScript, true)).is_equal(
		[WeaponScript, ItemScript],
	)
	assert_array(ClassUtils.get_script_inheritance_list(WeaponScript)).is_equal([ItemScript])
	assert_array(ClassUtils.get_script_inheritance_list(TrinketScript)).is_empty()


func test_get_script_inheritance_list_strings() -> void:
	var weapon_chain := ClassUtils.get_script_inheritance_list_strings(WeaponScript, true)
	assert_array(weapon_chain.slice(0, 2)).is_equal(["YardTestWeapon", "YardTestItem"])
	assert_str(weapon_chain.back()).is_equal("Object")

	# Unnamed scripts are listed by path.
	var trinket_chain := ClassUtils.get_script_inheritance_list_strings(TrinketScript, true)
	assert_array(trinket_chain).is_equal(
		[Fixtures.TRINKET_SCRIPT_PATH, "Resource", "RefCounted", "Object"],
	)


func test_sort_by_inheritance_puts_parents_first() -> void:
	assert_array(ClassUtils.sort_by_inheritance(["YardTestWeapon", "Resource", "YardTestItem"])).is_equal(
		["Resource", "YardTestItem", "YardTestWeapon"],
	)
	assert_array(ClassUtils.sort_by_inheritance([Fixtures.TRINKET_SCRIPT_PATH, "Resource"])).is_equal(
		["Resource", Fixtures.TRINKET_SCRIPT_PATH],
	)


func test_sort_by_inheritance_keeps_the_order_of_unrelated_classes() -> void:
	assert_array(ClassUtils.sort_by_inheritance(["Texture2D", "Gradient", "Curve"])).is_equal(
		["Texture2D", "Gradient", "Curve"],
	)


func test_is_class_of() -> void:
	assert_bool(ClassUtils.is_class_of("YardTestWeapon", "YardTestItem")).is_true()
	assert_bool(ClassUtils.is_class_of("YardTestItem", "YardTestWeapon")).is_false()
	assert_bool(ClassUtils.is_class_of("YardTestItem", "YardTestItem")).is_true()
	assert_bool(ClassUtils.is_class_of(&"Gradient", &"Resource")).is_true()
	assert_bool(ClassUtils.is_class_of("Node", "Resource")).is_false()
	assert_bool(ClassUtils.is_class_of("NotAClass", "Resource")).is_false()
	assert_bool(ClassUtils.is_class_of(3, "Resource")).is_false()


func test_is_class_of_accepts_scripts_and_instances() -> void:
	assert_bool(ClassUtils.is_class_of(WeaponScript, "Resource")).is_true()
	assert_bool(ClassUtils.is_class_of(load(Fixtures.SWORD_UID), "YardTestItem")).is_true()
	assert_bool(ClassUtils.is_class_of(load(Fixtures.POTION_UID), WeaponScript)).is_false()
	assert_bool(ClassUtils.is_class_of(Gradient.new(), "Resource")).is_true()


func test_is_class_of_unnamed_scripts_and_their_instances() -> void:
	assert_bool(ClassUtils.is_class_of(TrinketScript, "Resource")).is_true()
	assert_bool(ClassUtils.is_class_of(load(Fixtures.TRINKET_UID), "Resource")).is_true()
	assert_bool(ClassUtils.is_class_of(NodeScript, "Node")).is_true()
	assert_bool(ClassUtils.is_class_of(NodeScript, "Resource")).is_false()
	# A script stands for the class it defines, not for the class of the script object (GDScript).
	assert_bool(ClassUtils.is_class_of(TrinketScript, "Script")).is_false()
	assert_bool(ClassUtils.is_class_of(load(Fixtures.TRINKET_UID), "Script")).is_false()


func test_get_type_name() -> void:
	assert_str(ClassUtils.get_type_name(null)).is_equal("Nil")
	assert_str(ClassUtils.get_type_name(3)).is_equal("int")
	assert_str(ClassUtils.get_type_name(Gradient.new())).is_equal("Gradient")
	assert_str(ClassUtils.get_type_name(WeaponScript)).is_equal("YardTestWeapon")
	assert_str(ClassUtils.get_type_name(load(Fixtures.SWORD_UID))).is_equal("YardTestWeapon")


func test_get_type_name_of_an_unnamed_script_is_its_first_named_ancestor() -> void:
	assert_str(ClassUtils.get_type_name(TrinketScript)).is_equal("Resource")
	assert_str(ClassUtils.get_type_name(load(Fixtures.TRINKET_UID))).is_equal("Resource")
	assert_str(ClassUtils.get_type_name(NodeScript)).is_equal("Node")

	var unnamed_item_script := GDScript.new()
	unnamed_item_script.source_code = "extends \"%s\"" % Fixtures.ITEM_SCRIPT_PATH
	assert_int(unnamed_item_script.reload()).is_equal(OK)
	assert_str(ClassUtils.get_type_name(unnamed_item_script)).is_equal("YardTestItem")


func test_get_type_name_of_typed_collections() -> void:
	var ints: Array[int] = []
	var items: Array[ItemScript] = []
	var prices: Dictionary[StringName, int] = { }
	var anything: Dictionary[StringName, Variant] = { }
	assert_str(ClassUtils.get_type_name([])).is_equal("Array")
	assert_str(ClassUtils.get_type_name(ints)).is_equal("Array[int]")
	assert_str(ClassUtils.get_type_name(items)).is_equal("Array[YardTestItem]")
	assert_str(ClassUtils.get_type_name({ })).is_equal("Dictionary")
	assert_str(ClassUtils.get_type_name(prices)).is_equal("Dictionary[StringName,int]")
	assert_str(ClassUtils.get_type_name(anything)).is_equal("Dictionary[StringName,any]")


func test_is_native_is_script_and_is_valid() -> void:
	assert_bool(ClassUtils.is_native("Resource")).is_true()
	assert_bool(ClassUtils.is_native("YardTestItem")).is_false()
	assert_bool(ClassUtils.is_native("")).is_false()
	assert_bool(ClassUtils.is_script("YardTestItem")).is_true()
	assert_bool(ClassUtils.is_script(ItemScript)).is_true()
	assert_bool(ClassUtils.is_script("Resource")).is_false()
	assert_bool(ClassUtils.is_valid("YardTestItem")).is_true()
	assert_bool(ClassUtils.is_valid("Gradient")).is_true()
	assert_bool(ClassUtils.is_valid("NotAClass")).is_false()


func test_get_type() -> void:
	assert_object(ClassUtils.get_type("YardTestItem")).is_same(ItemScript)
	assert_object(ClassUtils.get_type("NotAClass")).is_null()


@warning_ignore("unused_parameter")
func test_get_type_of_a_native_class(
	do_skip: bool = ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration") == 2,
	skip_reason := "Known bug: get_type_unsafe() compiles untyped code, an error with strict warnings",
) -> void:
	assert_object(ClassUtils.get_type("Gradient")).is_not_null()


func test_get_class_name_or_path_from_prop() -> void:
	var weapon_category := _category_property("yard_test_weapon.gd", Fixtures.WEAPON_SCRIPT_PATH)
	var trinket_category := _category_property("unnamed_trinket.gd", Fixtures.TRINKET_SCRIPT_PATH)
	var native_category := _category_property("Resource", "Resource")
	var price_property := { &"name": "price", &"type": TYPE_INT, &"usage": 0, &"hint_string": "" }
	assert_str(ClassUtils.get_class_name_or_path_from_prop(weapon_category)).is_equal(
		"YardTestWeapon"
	)
	assert_str(ClassUtils.get_class_name_or_path_from_prop(trinket_category)).is_equal(
		Fixtures.TRINKET_SCRIPT_PATH,
	)
	assert_str(ClassUtils.get_class_name_or_path_from_prop(native_category)).is_equal("Resource")
	assert_str(ClassUtils.get_class_name_or_path_from_prop(price_property)).is_empty()


func test_get_class_property_names() -> void:
	assert_array(ClassUtils.get_class_property_names("YardTestWeapon")).contains(
		["damage", "price", "kind", "stats"],
	)
	assert_array(ClassUtils.get_class_property_names("Gradient")).contains(["offsets", "colors"])
	assert_array(ClassUtils.get_class_property_names("")).is_empty()


func test_get_property_declared_types() -> void:
	var sword: Resource = load(Fixtures.SWORD_UID)
	assert_array(ClassUtils.get_property_declared_types(sword, "price")).is_equal(["int"])
	assert_array(ClassUtils.get_property_declared_types(sword, "kind")).is_equal(["StringName"])
	assert_array(ClassUtils.get_property_declared_types(Gradient.new(), "colors")).is_equal(
		["PackedColorArray"],
	)
	assert_array(ClassUtils.get_property_declared_types(YardTestRoom.new(), "loot")).is_equal(
		["Array[YardTestItem]"],
	)
	assert_array(ClassUtils.get_property_declared_types(FontVariation.new(), "fallbacks")).is_equal(
		["Array[Font]"],
	)
	assert_array(ClassUtils.get_property_declared_types(sword, "missing")).is_empty()
	assert_array(ClassUtils.get_property_declared_types(3, "price")).is_empty()


func test_declared_types_of_collections_have_the_names_of_their_values() -> void:
	# The hints of GDScript, then of C#.
	var values: Dictionary[String, Variant] = {
		"2:": [] as Array[int],
		"2/2:A,B": [] as Array[int],
		"4/13:*.png": [] as Array[String],
		"24/17:YardTestItem": [] as Array[YardTestItem],
		"28:": [] as Array[Array],
		"2/0:": [] as Array[int],
		"21:;2:": { } as Dictionary[StringName, int],
		"4:;0:": { } as Dictionary[String, Variant],
		"2:;24/17:Gradient": { } as Dictionary[int, Gradient],
	}
	for hint_string in values:
		var value: Variant = values[hint_string]
		var types := ClassUtils.get_declared_types(
			typeof(value),
			PROPERTY_HINT_TYPE_STRING,
			hint_string,
		)
		assert_array(types).is_equal([ClassUtils.get_type_name(value)])
	var array_types := ClassUtils.get_declared_types(TYPE_ARRAY, PROPERTY_HINT_NONE, "")
	assert_array(array_types).is_equal(["Array"])
	array_types = ClassUtils.get_declared_types(TYPE_ARRAY, PROPERTY_HINT_ARRAY_TYPE, "StringName")
	assert_array(array_types).is_equal(["Array[StringName]"])


func test_convert_implicitly() -> void:
	assert_that(ClassUtils.convert_implicitly(3, ["float"])).is_equal(3.0)
	assert_that(ClassUtils.convert_implicitly(3, ["String"])).is_equal("3")
	assert_that(ClassUtils.convert_implicitly(true, ["int"])).is_equal(1)
	assert_that(ClassUtils.convert_implicitly("a", ["StringName"])).is_equal(&"a")
	assert_that(ClassUtils.convert_implicitly(Vector2(1.5, 2.0), ["Vector2i"])).is_equal(
		Vector2i(1, 2),
	)
	assert_that(ClassUtils.convert_implicitly([1, 2], ["PackedInt32Array"])).is_equal(
		PackedInt32Array([1, 2]),
	)
	assert_that(ClassUtils.convert_implicitly(3, ["Vector2"])).is_equal(3)
	assert_that(ClassUtils.convert_implicitly(null, ["String"])).is_null()


func test_is_assignable() -> void:
	assert_bool(ClassUtils.is_assignable(3, ["int"])).is_true()
	assert_bool(ClassUtils.is_assignable(3.0, ["int"])).is_false()
	assert_bool(ClassUtils.is_assignable(null, ["Resource"])).is_true()
	assert_bool(ClassUtils.is_assignable(null, ["int"])).is_false()
	assert_bool(ClassUtils.is_assignable(load(Fixtures.SWORD_UID), ["YardTestItem"])).is_true()
	assert_bool(ClassUtils.is_assignable(load(Fixtures.POTION_UID), ["YardTestWeapon"])).is_false()
	assert_bool(ClassUtils.is_assignable(Gradient.new(), ["Texture2D", "Gradient"])).is_true()
	# The name or the script of a class isn't an instance of it.
	assert_bool(ClassUtils.is_assignable("Material", ["Resource"])).is_false()
	assert_bool(ClassUtils.is_assignable(&"YardTestItem", ["YardTestItem"])).is_false()
	var item_script: Script = load(Fixtures.ITEM_SCRIPT_PATH)
	assert_bool(ClassUtils.is_assignable(item_script, ["YardTestItem"])).is_false()
	assert_bool(ClassUtils.is_assignable(item_script, ["Script"])).is_true()


func test_collections_are_assignable_if_their_elements_are() -> void:
	var names: Array[String] = ["a"]
	assert_bool(ClassUtils.is_assignable(names, ["Array[String]"])).is_true()
	assert_bool(ClassUtils.is_assignable(names, ["Array"])).is_true()
	assert_bool(ClassUtils.is_assignable(names, ["Array[YardTestRoom]"])).is_false()
	assert_bool(ClassUtils.is_assignable([] as Array[String], ["Array[int]"])).is_false()
	# A C# array has no type: only its hint tells what it holds.
	assert_bool(ClassUtils.is_assignable(["a"], ["Array[String]"])).is_true()
	assert_bool(ClassUtils.is_assignable(["a", 1], ["Array[String]"])).is_false()
	assert_bool(ClassUtils.is_assignable([null, YardTestRoom.new()], ["Array[YardTestRoom]"])).is_true()
	assert_bool(ClassUtils.is_assignable({ "a": 1 }, ["Dictionary[String,int]"])).is_true()
	assert_bool(ClassUtils.is_assignable({ "a": 1 }, ["Dictionary[String,any]"])).is_true()
	assert_bool(ClassUtils.is_assignable({ "a": "b" }, ["Dictionary[String,int]"])).is_false()
	assert_bool(ClassUtils.is_assignable({ "a": 1 }, ["Array[String]"])).is_false()


func test_convert_collection_gives_an_array_the_type_of_the_one_it_replaces() -> void:
	var names: Array[String] = ["a"]
	assert_bool(ClassUtils.convert_collection(["b"], names).is_same_typed(names)).is_true()
	assert_that(ClassUtils.convert_collection([1], names)).is_equal([1])
	assert_bool(ClassUtils.convert_collection([1], names).is_typed()).is_false()
	assert_bool(ClassUtils.convert_collection(["b"], []).is_typed()).is_false()
	var rooms: Dictionary[int, YardTestRoom] = { }
	var room := YardTestRoom.new()
	var converted_rooms: Dictionary = ClassUtils.convert_collection({ 1: room }, rooms)
	assert_bool(converted_rooms.is_same_typed(rooms)).is_true()
	assert_object(converted_rooms[1]).is_same(room)
	assert_that(ClassUtils.convert_collection(3, 5)).is_equal(3)
	assert_that(ClassUtils.convert_collection(["b"], null)).is_equal(["b"])


func test_get_default_value() -> void:
	var sword: Resource = load(Fixtures.SWORD_UID)
	# Declared by the native class, not by the script.
	assert_that(ClassUtils.get_default_value(sword, &"resource_name")).is_equal("")
	assert_that(ClassUtils.get_default_value(sword, &"stats")).is_null()
	assert_that(ClassUtils.get_default_value(Gradient.new(), &"offsets")).is_equal(
		PackedFloat32Array([0.0, 1.0]),
	)
	assert_that(ClassUtils.get_default_value(RevertedResource.new(), &"price")).is_equal(7)


func test_duplicate_value_shares_only_the_resources_that_have_a_file() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_object(ClassUtils.duplicate_value(potion)).is_same(potion)
	assert_object(ClassUtils.duplicate_value(ItemScript)).is_same(ItemScript)

	var stats: Resource = potion.get(&"stats")
	var copy: Resource = ClassUtils.duplicate_value(stats)
	assert_object(copy).is_not_same(stats)
	assert_object(copy.get_script()).is_same(stats.get_script())
	assert_that(copy.get(&"power")).is_equal(stats.get(&"power"))
	assert_that(ClassUtils.duplicate_value(3)).is_equal(3)
	assert_that(ClassUtils.duplicate_value(null)).is_null()


func test_duplicate_value_copies_what_a_value_holds() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	var hall := YardTestRoom.new()
	hall.title = "Hall"
	hall.loot = [potion]
	hall.side_rooms = [YardTestRoom.new()]
	var rooms: Array[YardTestRoom] = [hall]
	var copies: Array = ClassUtils.duplicate_value(rooms)
	assert_bool(copies.is_same_typed(rooms)).is_true()

	var copy: Resource = copies[0]
	assert_object(copy).is_not_same(hall)
	assert_str(copy.get(&"title")).is_equal("Hall")
	assert_object(copy.get(&"loot")[0]).is_same(potion)
	assert_object(copy.get(&"side_rooms")[0]).is_not_same(hall.side_rooms[0])
	copy.get(&"loot").clear()
	assert_array(hall.loot).is_equal([potion])


func test_duplicate_value_copies_dictionaries_and_packed_arrays() -> void:
	var gradient := Gradient.new()
	var gradients: Dictionary[StringName, Gradient] = { &"fog": gradient }
	var copied_gradients: Dictionary = ClassUtils.duplicate_value(gradients)
	assert_bool(copied_gradients.is_same_typed(gradients)).is_true()
	assert_object(copied_gradients[&"fog"]).is_not_same(gradient)

	var numbers := PackedInt32Array([1, 2])
	var copied_numbers: PackedInt32Array = ClassUtils.duplicate_value(numbers)
	copied_numbers.append(3)
	assert_that(numbers).is_equal(PackedInt32Array([1, 2]))


func test_duplicate_value_of_resources_that_hold_each_other() -> void:
	var hall := YardTestRoom.new()
	var closet := YardTestRoom.new()
	hall.side_rooms = [closet]
	closet.side_rooms = [hall]
	var copy: Resource = ClassUtils.duplicate_value(hall)
	var copied_closet: Resource = copy.get(&"side_rooms")[0]
	assert_object(copied_closet).is_not_same(closet)
	assert_object(copied_closet.get(&"side_rooms")[0]).is_same(copy)
	# They would keep each other in memory.
	hall.side_rooms = []
	copy.set(&"side_rooms", [] as Array[YardTestRoom])


func test_get_type_builtin_default_value() -> void:
	assert_that(ClassUtils.get_type_builtin_default_value(TYPE_INT)).is_equal(0)
	assert_that(ClassUtils.get_type_builtin_default_value(TYPE_STRING_NAME)).is_equal(&"")
	assert_that(ClassUtils.get_type_builtin_default_value(TYPE_COLOR)).is_equal(Color())
	assert_that(ClassUtils.get_type_builtin_default_value(TYPE_NIL)).is_null()


func _category_property(category_name: String, hint_string: String) -> Dictionary:
	return {
		&"name": category_name,
		&"type": TYPE_NIL,
		&"usage": PROPERTY_USAGE_CATEGORY,
		&"hint_string": hint_string,
	}
