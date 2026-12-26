# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Boolean columns: the checkbox toggled by a click on it or by Enter.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const BooleanColumn := Namespace.BooleanColumn

var _table: DataTable
var _column: BooleanColumn


func before_test() -> void:
	_column = BooleanColumn.new(&"column", "", TYPE_BOOL)
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [_column]
	_table.columns = columns
	_table.set_rows({ &"row": { &"column": false } })


func _click(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = true
	_table._gui_input(event)
	event = event.duplicate()
	event.pressed = false
	_table._gui_input(event)
	# The next click is a click of its own, not the second of a double-click.
	_table._double_click_timer.stop()


func test_sort_key_puts_false_first() -> void:
	assert_that(_column._get_sort_key(true)).is_equal(1)
	assert_that(_column._get_sort_key(false)).is_equal(0)


func test_the_checkbox_needs_no_tooltip() -> void:
	assert_str(_column._get_tooltip(&"row", true)).is_empty()


func test_has_no_editor() -> void:
	assert_bool(_column.has_editor()).is_false()
	assert_bool(_table.edit_cell(&"row", &"column")).is_false()


func test_enter_toggles_the_active_cell() -> void:
	_table.grab_focus()
	_table.set_active_cell(&"row", &"column")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	_table._gui_input(enter)
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(true)
	assert_bool(_table.is_editing()).is_false()


func test_a_click_on_the_checkbox_toggles_it() -> void:
	var rect := _table.get_cell_rect(&"row", &"column")
	_click(rect.get_center())
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(true)
	_click(rect.get_center())
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(false)


func test_a_click_beside_the_checkbox_does_not_toggle_it() -> void:
	var rect := _table.get_cell_rect(&"row", &"column")
	_click(rect.position + Vector2(2.0, rect.size.y / 2.0))
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(false)


func test_other_keys_do_not_toggle_it() -> void:
	_table.grab_focus()
	_table.set_active_cell(&"row", &"column")
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	_table._gui_input(key)
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(false)
