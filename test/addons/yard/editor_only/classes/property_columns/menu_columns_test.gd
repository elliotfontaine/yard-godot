# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Menu columns: enums, input actions, registry entries and bit flags, and their PopupMenu.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const PopupMenuColumn := Namespace.PopupMenuColumn
const EnumColumn := Namespace.EnumColumn
const InputNameColumn := Namespace.InputNameColumn
const RegistryEntryColumn := Namespace.RegistryEntryColumn
const BitFlagsColumn := Namespace.BitFlagsColumn
const RegistryIO := Namespace.RegistryIO

# Custom hints have no PropertyHint member.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _table: DataTable
var _edits: Array = []


func _enum_column(type: Variant.Type, hint: PropertyHint, hint_string: String) -> EnumColumn:
	return _set_hint(EnumColumn.new(&"column", "", type), hint, hint_string)


func _flags_column(hint: PropertyHint, hint_string: String = "") -> BitFlagsColumn:
	return _set_hint(BitFlagsColumn.new(&"column", "", TYPE_INT), hint, hint_string)


func _set_hint(column: PropertyColumn, hint: PropertyHint, hint_string: String) -> PropertyColumn:
	column.property_hint = hint
	column.hint_string = hint_string
	return column


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor. The edits are appended to [member _edits].
func _edit(column: PropertyColumn, value: Variant) -> Control:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })
	_edits = []
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edits.append([edit.old_value, edit.new_value])
	)
	_table.edit_cell(&"row", column.id)
	return _table._editor


func _get_menu(editor: Control) -> PopupMenu:
	return editor.find_children("*", "PopupMenu", false, false)[0]


## Closes the menu as a click away from it does, and waits for the column to notice.
func _close(popup_menu: PopupMenu) -> void:
	popup_menu.hide()
	await get_tree().create_timer(PopupMenuColumn.ITEM_DELAY * 3).timeout


func _get_checked_items(popup_menu: PopupMenu) -> Array[bool]:
	var checked: Array[bool] = []
	for idx in popup_menu.item_count:
		checked.append(popup_menu.is_item_checked(idx))
	return checked


#region Enums

func test_parse_enum_hint_string() -> void:
	assert_dict(EnumColumn.parse_enum_hint_string("A,B,C")).is_equal({ 0: "A", 1: "B", 2: "C" })
	assert_dict(EnumColumn.parse_enum_hint_string("A,B:4,C")).is_equal({ 0: "A", 4: "B", 5: "C" })
	assert_dict(EnumColumn.parse_enum_hint_string("Low:-1,High")) \
			.is_equal({ -1: "Low", 0: "High" })
	assert_dict(EnumColumn.parse_enum_hint_string("")).is_empty()


func test_numeric_enum_choices() -> void:
	var column := _enum_column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High:5")
	assert_dict(column.get_menu_choices()).is_equal({ 0: "Low", 5: "High" })
	assert_that(column._get_sort_key(5)).is_equal(5.0)


func test_string_enum_choices() -> void:
	var column := _enum_column(TYPE_STRING, PROPERTY_HINT_ENUM, "red,green")
	assert_dict(column.get_menu_choices()).is_equal({ "red": "red", "green": "green" })
	assert_that(column._get_sort_key("red")).is_equal("red")


func test_only_suggestions_take_a_custom_value() -> void:
	assert_bool(_enum_column(TYPE_STRING, PROPERTY_HINT_ENUM, "a").allows_custom_value()).is_false()
	var column := _enum_column(TYPE_STRING_NAME, PROPERTY_HINT_ENUM_SUGGESTION, "a")
	assert_bool(column.allows_custom_value()).is_true()


func test_picking_a_choice_commits_it_in_the_type_of_the_column() -> void:
	var column := _enum_column(TYPE_STRING_NAME, PROPERTY_HINT_ENUM, "red,green")
	var popup_menu := _get_menu(_edit(column, &"red"))
	assert_bool(popup_menu.visible).is_true()
	assert_array(_get_checked_items(popup_menu)).is_equal([true, false])
	popup_menu.index_pressed.emit(1)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[&"red", &"green"]])
	assert_int(typeof(_table.get_cell_value(&"row", &"column"))).is_equal(TYPE_STRING_NAME)


func test_picking_a_numeric_choice_commits_its_value() -> void:
	var column := _enum_column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High:5")
	_get_menu(_edit(column, 0)).index_pressed.emit(1)
	assert_array(_edits).is_equal([[0, 5]])


func test_closing_the_menu_cancels_the_edit() -> void:
	var column := _enum_column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High")
	await _close(_get_menu(_edit(column, 1)))
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()


@warning_ignore("unused_parameter")
func test_the_custom_value_item_swaps_the_menu_for_a_line_edit(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column := _enum_column(TYPE_STRING, PROPERTY_HINT_ENUM_SUGGESTION, "a,b")
	var editor := _edit(column, "typed")
	var popup_menu := _get_menu(editor)
	# The typed value comes first, then an empty choice, the choices and the custom value item.
	assert_str(popup_menu.get_item_text(0)).is_equal("typed")
	assert_array(_get_checked_items(popup_menu)) \
			.is_equal([true, false, false, false, false, false, false])
	popup_menu.index_pressed.emit(popup_menu.item_count - 1)
	var line_edit: LineEdit = editor.find_children("*", "LineEdit", false, false)[0]
	assert_str(line_edit.text).is_equal("typed")
	assert_bool(line_edit.has_focus()).is_true()
	await _close(popup_menu)
	assert_bool(_table.is_editing()).is_true()
	line_edit.text = "other"
	line_edit.text_submitted.emit("other")
	assert_array(_edits).is_equal([["typed", "other"]])

#endregion


#region Input actions and registry entries

func test_input_actions_list_project_actions_before_builtin_ones() -> void:
	const SETTING := "input/yard_test_action"
	ProjectSettings.set_setting(SETTING, { "deadzone": 0.2, "events": [] })
	ProjectSettings.set_setting(SETTING + ".macos", { "deadzone": 0.2, "events": [] })

	var actions := InputNameColumn.get_input_actions(false)
	var actions_with_builtin := InputNameColumn.get_input_actions(true)

	ProjectSettings.set_setting(SETTING, null)
	ProjectSettings.set_setting(SETTING + ".macos", null)
	assert_array(actions).contains(["yard_test_action"]).not_contains(["ui_accept"])
	assert_array(actions).not_contains(["yard_test_action.macos"])
	assert_array(actions_with_builtin).contains(["yard_test_action", "ui_accept"])
	assert_int(actions_with_builtin.find("yard_test_action")) \
			.is_less(actions_with_builtin.find("ui_accept"))


func test_input_name_options_come_from_the_hint_string() -> void:
	var column: InputNameColumn = _set_hint(
		InputNameColumn.new(&"column", "", TYPE_STRING),
		InputNameColumn.PROPERTY_HINT_INPUT_NAME as PropertyHint,
		"show_builtin, loose_mode",
	)
	assert_bool(column.allows_custom_value()).is_true()
	assert_dict(column.get_menu_choices()).contains_keys(["ui_accept"])
	column.hint_string = ""
	assert_bool(column.allows_custom_value()).is_false()
	assert_dict(column.get_menu_choices()).not_contains_keys(["ui_accept"])


func test_registry_entry_choices_follow_the_sort_option() -> void:
	var custom_hint := RegistryIO.CustomHint.parse("%s,sort=-price" % Fixtures.SHOP_REGISTRY_PATH)
	assert_array(RegistryEntryColumn._get_registry_choices(custom_hint).keys()).is_equal(
		["elixir", "sword", "potion"],
	)


func test_registry_entry_tooltip_names_the_registry() -> void:
	var column: RegistryEntryColumn = _set_hint(
		RegistryEntryColumn.new(&"column", "", TYPE_STRING_NAME),
		REGISTRY_HINT,
		Fixtures.SHOP_REGISTRY_PATH,
	)
	assert_str(column._get_tooltip(&"row", &"potion")).is_equal('Registry: shop.tres\n&"potion"')

#endregion


#region Bit flags

func test_bit_flags_implicit_values_follow_item_position() -> void:
	var column := _flags_column(PROPERTY_HINT_FLAGS, "A,B,C:8")
	assert_dict(column.get_flags()).is_equal({ 1: "A", 2: "B", 8: "C" })


func test_bit_flags_filter_text_lists_the_set_flags() -> void:
	var column := _flags_column(PROPERTY_HINT_FLAGS, "Fire,Water,Earth")
	assert_str(column._get_filter_text(5)).is_equal("Fire Earth")
	assert_str(column._get_filter_text(0)).is_equal("")
	assert_that(column._get_sort_key(5)).is_equal("5")


func test_bit_flags_composite_flag_needs_all_its_bits() -> void:
	var column := _flags_column(PROPERTY_HINT_FLAGS, "A:1,B:2,AB:3,C:4")
	assert_str(column._get_filter_text(1)).is_equal("A")
	assert_str(column._get_filter_text(3)).is_equal("A B AB")
	assert_str(column._get_filter_text(6)).is_equal("B C")


func test_bit_flags_zero_flag_is_never_set() -> void:
	var column := _flags_column(PROPERTY_HINT_FLAGS, "NONE:0,A:1")
	assert_str(column._get_filter_text(0)).is_equal("")
	assert_str(column._get_filter_text(1)).is_equal("A")


func test_layers_go_by_their_project_settings_names() -> void:
	const SETTING := "layer_names/2d_physics/layer_%d"
	var previous_names: Array[String] = [
		ProjectSettings.get_setting(SETTING % 1),
		ProjectSettings.get_setting(SETTING % 3),
	]
	ProjectSettings.set_setting(SETTING % 1, "World")
	ProjectSettings.set_setting(SETTING % 3, "Enemies")
	# The column caches its flags: they keep the names after the settings are restored.
	var column := _flags_column(PROPERTY_HINT_LAYERS_2D_PHYSICS)
	var flags := column.get_flags()
	ProjectSettings.set_setting(SETTING % 1, previous_names[0])
	ProjectSettings.set_setting(SETTING % 3, previous_names[1])

	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1]).is_equal("World")
	assert_str(flags[1 << 2]).is_equal("Enemies")
	assert_str(column._get_filter_text(0b101)).is_equal("World Enemies")


func test_layers_without_a_name_go_by_their_number() -> void:
	var flags := _flags_column(PROPERTY_HINT_LAYERS_AVOIDANCE).get_flags()
	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1 << 31]).is_equal(BitFlagsColumn.editor_tr("Layer %d") % 32)


func test_render_layers_stop_at_twenty() -> void:
	var flags := _flags_column(PROPERTY_HINT_LAYERS_3D_RENDER).get_flags()
	assert_array(flags.keys()).has_size(20).contains([1 << 19]).not_contains([1 << 20])


func test_flags_toggle_in_the_menu_and_commit_when_it_closes() -> void:
	var popup_menu := _get_menu(_edit(_flags_column(PROPERTY_HINT_FLAGS, "A,B,C"), 1))
	assert_array(_get_checked_items(popup_menu)).is_equal([true, false, false])
	popup_menu.index_pressed.emit(2)
	popup_menu.index_pressed.emit(0)
	assert_array(_get_checked_items(popup_menu)).is_equal([false, false, true])
	assert_bool(_table.is_editing()).is_true()
	await _close(popup_menu)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[1, 4]])


func test_closing_the_flags_menu_unchanged_saves_nothing() -> void:
	# An empty cell: the table ignores a commit of the value that a cell already has.
	var popup_menu := _get_menu(_edit(_flags_column(PROPERTY_HINT_FLAGS, "A,B"), null))
	await _close(popup_menu)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()


func test_escape_in_the_flags_menu_cancels_the_edit() -> void:
	var popup_menu := _get_menu(_edit(_flags_column(PROPERTY_HINT_FLAGS, "A,B,C"), 1))
	popup_menu.index_pressed.emit(2)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	assert_bool(_table.is_editing()).is_false()
	await get_tree().create_timer(PopupMenuColumn.ITEM_DELAY * 3).timeout
	assert_array(_edits).is_empty()


func test_flags_of_an_empty_cell_start_cleared() -> void:
	var popup_menu := _get_menu(_edit(_flags_column(PROPERTY_HINT_FLAGS, "A,B"), null))
	assert_array(_get_checked_items(popup_menu)).is_equal([false, false])
	popup_menu.index_pressed.emit(1)
	await _close(popup_menu)
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(2)

#endregion
