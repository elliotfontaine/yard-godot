# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Selecting the cells of several rows and columns of the generic spreadsheet. The cells are named as
## in spreadsheets: "b2" is in the second row of the column b.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)
const DataTableTextColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_text_column.gd"
)

var _table: DataTable
## The cells edited since the start of the test, and those that were refused.
var _edited_cells: Array[String] = []
var _refused_cells: Array[String] = []


## Changes its cells on a click or on Enter.
class ToggleColumn extends DataTableColumn:
	func _cell_input(event: InputEvent, _rect: Rect2, _row: StringName, value: Variant) -> bool:
		var mouse_button := event as InputEventMouseButton
		if event.is_action_pressed(&"ui_accept") or (mouse_button and mouse_button.pressed):
			commit_edit(not value)
			return true
		return false


## Handles the presses, as a slider does. Its cells only have their own values.
class SliderColumn extends DataTableTextColumn:
	func _cell_input(event: InputEvent, _rect: Rect2, _row: StringName, _value: Variant) -> bool:
		return event is InputEventMouseButton


	func _can_hold(_value: Variant) -> bool:
		return false


## Records the rects it is drawn in.
class RecordedStyle extends StyleBox:
	var rects: Array[Rect2] = []


	func _draw(_canvas_item: RID, rect: Rect2) -> void:
		rects.append(rect)


func before_test() -> void:
	_edited_cells = []
	_refused_cells = []
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [
		DataTableTextColumn.new(&"a"),
		DataTableTextColumn.new(&"b"),
		DataTableTextColumn.new(&"c"),
		DataTableTextColumn.new(&"d"),
		ToggleColumn.new(&"e"),
	]
	for column in columns:
		column.width = 100.0
	_table.columns = columns
	var rows: Dictionary[StringName, Dictionary] = { }
	for number in range(1, 31):
		rows[StringName(str(number))] = { &"a": "", &"b": "", &"c": "", &"d": "", &"e": false }
	_table.set_rows(rows)
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edited_cells.append("%s%s" % [edit.column, edit.row])
			for edit in refused:
				_refused_cells.append("%s%s" % [edit.column, edit.row]),
	)


func _get_center(cell: String) -> Vector2:
	return _table.get_cell_rect(cell.substr(1), cell.left(1)).get_center()


func _send_mouse_button(
	position: Vector2,
	is_pressed: bool,
	modifiers := 0,
	button_index := MOUSE_BUTTON_LEFT,
) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button_index
	event.pressed = is_pressed
	event.shift_pressed = (modifiers & KEY_MASK_SHIFT) != 0
	event.command_or_control_autoremap = (modifiers & KEY_MASK_CMD_OR_CTRL) != 0
	get_viewport().push_input(event)


func _click(cell: String, modifiers := 0, button_index := MOUSE_BUTTON_LEFT) -> void:
	_send_mouse_button(_get_center(cell), true, modifiers, button_index)
	_send_mouse_button(_get_center(cell), false, modifiers, button_index)


func _move_mouse(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	_table._gui_input(event)


func _press_key(keycode: Key, modifiers := 0) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.shift_pressed = (modifiers & KEY_MASK_SHIFT) != 0
	event.command_or_control_autoremap = (modifiers & KEY_MASK_CMD_OR_CTRL) != 0
	_table.grab_focus()
	_table._gui_input(event)


## Selects the cells between these ones. The first one becomes active.
func _select(first_cell: String, last_cell: String) -> void:
	_table.set_active_cell(first_cell.substr(1), first_cell.left(1))
	_click(last_cell, KEY_MASK_SHIFT)


func _assert_selected(rows: String, columns: String, active_cell: String) -> void:
	assert_str(" ".join(_table.get_selected_rows())).is_equal(rows)
	assert_str(" ".join(_table.get_selected_columns())).is_equal(columns)
	assert_str("%s%s" % [_table.get_active_column(), _table.get_active_row()]).is_equal(active_cell)


func test_shift_and_arrows_extend_the_selection_from_the_active_cell() -> void:
	_table.set_active_cell(&"3", &"b")
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_assert_selected("3 4", "b c d", "b3")
	# Past the active cell, on the other side.
	for _step in 3:
		_press_key(KEY_LEFT, KEY_MASK_SHIFT)
	_assert_selected("3 4", "a b", "b3")
	for _step in 2:
		_press_key(KEY_UP, KEY_MASK_SHIFT)
	_assert_selected("2 3", "a b", "b3")
	_press_key(KEY_RIGHT)
	_assert_selected("3", "c", "c3")


func test_shift_and_arrows_move_the_corner_opposite_to_the_active_cell() -> void:
	_select("d4", "b2")
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("3 4", "c d", "d4")

	_select("b4", "d2")
	_press_key(KEY_UP, KEY_MASK_SHIFT)
	_press_key(KEY_LEFT, KEY_MASK_SHIFT)
	_assert_selected("1 2 3 4", "b c", "b4")


func test_shift_and_arrows_start_from_an_active_cell_inside_the_selection() -> void:
	_select("b2", "e5")
	_click("c3", 0, MOUSE_BUTTON_RIGHT)
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_assert_selected("3 4", "c", "c3")

	# Only inside on one axis: the rows still go to the other end.
	_select("b2", "d5")
	_click("c2", 0, MOUSE_BUTTON_RIGHT)
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_assert_selected("2 3 4 5 6", "c", "c2")


func test_shift_and_arrows_start_from_an_active_cell_out_of_the_selection() -> void:
	_select("b2", "c3")
	for _step in 2:
		_press_key(KEY_RIGHT, KEY_MASK_CMD_OR_CTRL)
	_assert_selected("2 3", "b c", "d2")
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_assert_selected("2 3", "d", "d2")

	_table.deselect_all()
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("2", "d e", "d2")


func test_shift_and_arrows_only_extend_the_rows_next_to_the_active_one() -> void:
	_table.set_active_cell(&"5", &"b")
	_table.set_selected_rows([&"2", &"5", &"6", &"9"])
	_press_key(KEY_DOWN, KEY_MASK_SHIFT)
	_assert_selected("5 6 7", "b", "b5")


func test_shift_and_arrows_shrink_the_selection_of_all_rows() -> void:
	_table.set_active_cell(&"1", &"b")
	_table.select_all()
	_press_key(KEY_UP, KEY_MASK_SHIFT)
	assert_int(_table.get_selected_rows().size()).is_equal(29)
	assert_bool(_table.is_row_selected(&"30")).is_false()

	_table.set_active_cell(&"5", &"b")
	_table.select_all()
	_press_key(KEY_UP, KEY_MASK_SHIFT)
	_assert_selected("4 5", "b", "b5")


func test_shift_scrolls_to_the_corner_and_not_to_the_active_cell() -> void:
	_table.size.x = 250.0
	await get_tree().process_frame
	_table.set_active_cell(&"2", &"b")
	for _step in 2:
		_press_key(KEY_PAGEDOWN, KEY_MASK_SHIFT)
	assert_bool(_is_in_view(_table.get_selected_rows().back(), &"b")).is_true()
	assert_bool(_is_in_view(&"2", &"b")).is_false()
	_press_key(KEY_END, KEY_MASK_SHIFT)
	assert_int(_table.get_selected_rows().size()).is_equal(29)
	assert_bool(_is_in_view(&"30", &"e")).is_true()

	_press_key(KEY_HOME, KEY_MASK_SHIFT)
	_assert_selected("1 2", "a b", "b2")
	assert_bool(_is_in_view(&"1", &"a")).is_true()


func _is_in_view(row: StringName, column: StringName) -> bool:
	return _table.get_cell_rect(row, column).has_area()


func test_shift_click_extends_the_selection_from_the_active_cell() -> void:
	_select("d4", "b2")
	_assert_selected("2 3 4", "b c d", "d4")
	_click("e5", KEY_MASK_SHIFT)
	_assert_selected("4 5", "d e", "d4")


func test_shift_without_an_active_cell_selects_one_cell() -> void:
	_click("c3", KEY_MASK_SHIFT)
	_assert_selected("3", "c", "c3")
	_table.set_active_cell(&"", &"")
	_press_key(KEY_END, KEY_MASK_SHIFT)
	_assert_selected("30", "e", "e30")


func test_dragging_selects_up_to_the_cell_under_the_mouse() -> void:
	_send_mouse_button(_get_center("b2"), true)
	_assert_selected("2", "b", "b2")
	_move_mouse(_get_center("d4"))
	_assert_selected("2 3 4", "b c d", "b2")
	_move_mouse(_get_center("a1"))
	_assert_selected("1 2", "a b", "b2")
	_send_mouse_button(_get_center("a1"), false)
	_move_mouse(_get_center("d4"))
	_assert_selected("1 2", "a b", "b2")

	# From the active cell.
	_send_mouse_button(_get_center("c3"), true, KEY_MASK_SHIFT)
	_move_mouse(_get_center("c4"))
	_send_mouse_button(_get_center("c4"), false)
	_assert_selected("2 3 4", "b c", "b2")


func test_a_drag_that_changes_nothing_redraws_nothing() -> void:
	_send_mouse_button(_get_center("b2"), true)
	_move_mouse(_get_center("c3"))
	await get_tree().process_frame
	var events: Array[String] = []
	_table.draw.connect(
		func() -> void:
			events.append("draw"),
	)
	_table.selection_changed.connect(
		func() -> void:
			events.append("selection_changed"),
	)
	_table.active_cell_changed.connect(
		func(_row: StringName, _column: StringName) -> void:
			events.append("active_cell_changed"),
	)
	_move_mouse(_get_center("c3") + Vector2(3.0, 1.0))
	# The timer of the drag ticks several times.
	await get_tree().create_timer(0.2).timeout
	assert_array(events).is_empty()

	_move_mouse(_get_center("c4"))
	await get_tree().process_frame
	assert_array(events).is_equal(["selection_changed", "draw"])
	_send_mouse_button(_get_center("c4"), false)


func test_dragging_out_of_the_table_scrolls_it() -> void:
	_table.size.x = 250.0
	_table.get_column(&"a").frozen = true
	await get_tree().process_frame
	_send_mouse_button(_get_center("b3"), true)
	# Where the column c is cut by the edge, then where the column d would be.
	_move_mouse(Vector2(_table.size.x + 20.0, _get_center("b3").y))
	_assert_selected("3", "b c", "b3")
	_move_mouse(Vector2(_table.size.x + 20.0, _get_center("c3").y))
	_assert_selected("3", "b c d", "b3")
	assert_bool(_is_in_view(&"3", &"d")).is_true()

	_move_mouse(Vector2(_table.size.x + 2000.0, _table.size.y + 20.0))
	var reached_row_count := _table.get_selected_rows().size()
	assert_str(_table.get_selected_columns().back()).is_equal("e")
	assert_int(reached_row_count).is_greater(1)
	# The mouse stays there.
	await get_tree().create_timer(0.2).timeout
	assert_int(_table.get_selected_rows().size()).is_greater(reached_row_count)
	assert_float(_table.scroll_vertical).is_greater(0.0)

	_move_mouse(Vector2(50.0, -5000.0))
	_assert_selected("1 2 3", "a b", "b3")
	assert_float(_table.scroll_vertical).is_equal(0.0)
	_send_mouse_button(Vector2.ZERO, false)


func test_escape_ends_the_drag() -> void:
	_send_mouse_button(_get_center("b2"), true)
	_move_mouse(_get_center("c3"))
	_press_key(KEY_ESCAPE)
	_move_mouse(_get_center("d4"))
	_assert_selected("", "", "")
	_send_mouse_button(_get_center("d4"), false)


func test_ctrl_click_changes_the_columns_only_out_of_the_selected_ones() -> void:
	_select("b2", "d3")
	_click("c6", KEY_MASK_CMD_OR_CTRL)
	_assert_selected("2 3 6", "b c d", "c6")
	_click("b3", KEY_MASK_CMD_OR_CTRL)
	_assert_selected("2 6", "b c d", "b6")
	_click("e8", KEY_MASK_CMD_OR_CTRL)
	_assert_selected("2 6 8", "e", "e8")
	# The next range starts there.
	_click("d9", KEY_MASK_SHIFT)
	_assert_selected("8 9", "d e", "e8")


func test_right_click_keeps_the_selected_rows_and_columns_it_clicks_in() -> void:
	_select("b2", "d3")
	_click("c2", 0, MOUSE_BUTTON_RIGHT)
	_assert_selected("2 3", "b c d", "c2")
	_click("e2", 0, MOUSE_BUTTON_RIGHT)
	_assert_selected("2 3", "e", "e2")
	_click("a5", 0, MOUSE_BUTTON_RIGHT)
	_assert_selected("5", "a", "a5")


func test_selecting_rows_keeps_the_columns_if_the_active_one_is_selected() -> void:
	_select("c2", "b3")
	_table.set_selected_rows([&"1", &"5"])
	_assert_selected("1 5", "b c", "c2")
	_table.select_all()
	assert_int(_table.get_selected_rows().size()).is_equal(30)
	assert_array(_table.get_selected_columns()).is_equal([&"b", &"c"])

	_press_key(KEY_RIGHT, KEY_MASK_CMD_OR_CTRL)
	assert_array(_table.get_selected_columns()).is_equal([&"b", &"c"])
	_table.set_selected_rows([&"1", &"3"])
	_assert_selected("1 3", "d", "d2")

	_table.deselect_all()
	_assert_selected("", "", "d2")


func test_removed_rows_and_columns_are_deselected() -> void:
	_select("b2", "d3")
	_table.get_column(&"d").visible = false
	_assert_selected("2 3", "b c", "b2")
	# The next column is now the column e.
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("2 3", "b c e", "b2")
	_table.remove_column(&"b")
	_assert_selected("2 3", "c e", "")

	_table.remove_row(&"2")
	_assert_selected("3", "c e", "")
	_table.remove_row(&"3")
	_assert_selected("", "", "")


func test_moved_columns_stay_selected_in_display_order() -> void:
	_select("b2", "d2")
	_table.get_column(&"d").frozen = true
	_assert_selected("2", "d b c", "b2")
	# The column a is now between the columns d and b.
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("2", "b c e", "b2")


func test_other_select_modes_select_one_cell() -> void:
	_select("b2", "c3")
	_table.select_mode = DataTable.SelectMode.SELECT_SINGLE
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("2", "c", "c2")
	_click("d3", KEY_MASK_SHIFT)
	_assert_selected("3", "d", "d3")
	_send_mouse_button(_get_center("a1"), true)
	_move_mouse(_get_center("b2"))
	_send_mouse_button(_get_center("b2"), false)
	_assert_selected("1", "a", "a1")

	_table.select_mode = DataTable.SelectMode.SELECT_NONE
	_click("c3")
	_assert_selected("", "", "c3")


func test_selection_changed_follows_the_selected_columns() -> void:
	var changes: Array[Array] = []
	_table.set_active_cell(&"2", &"b")
	_table.selection_changed.connect(
		func() -> void:
			changes.append(_table.get_selected_columns()),
	)
	_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_press_key(KEY_RIGHT, KEY_MASK_CMD_OR_CTRL)
	_press_key(KEY_RIGHT)
	_table.get_column(&"d").visible = false
	assert_array(changes).is_equal([[&"b", &"c"], [&"d"], []])


func test_every_selected_cell_is_marked_except_the_active_one() -> void:
	var style := RecordedStyle.new()
	_table.add_theme_stylebox_override(&"selected_cell", style)
	_select("c3", "b2")
	assert_array(await _get_drawn_cells(style)).contains_exactly_in_any_order(["b2", "b3", "c2"])
	# The active cell is out of the selected columns, so it would be edited alone.
	_press_key(KEY_RIGHT, KEY_MASK_CMD_OR_CTRL)
	assert_array(await _get_drawn_cells(style)).is_empty()


func _get_drawn_cells(style: RecordedStyle) -> Array[String]:
	await get_tree().process_frame
	style.rects.clear()
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var cells: Array[String] = []
	for rect in style.rects:
		var center := rect.get_center()
		cells.append(_table.get_column_at_position(center) + _table.get_row_at_position(center))
	return cells


func test_reset_changes_every_selected_cell() -> void:
	_select("b2", "c3")
	_table.reset_cells()
	assert_array(_edited_cells).is_equal(["b2", "c2", "b3", "c3"])
	_assert_selected("2 3", "b c", "b2")


func test_an_edit_changes_the_selected_columns_that_can_hold_its_value() -> void:
	# The column e holds no text, and is now between the columns a and b.
	_table.get_column(&"a").frozen = true
	_table.get_column(&"e").frozen = true
	_select("a2", "b3")
	assert_bool(_table.edit_cell(&"2", &"a")).is_true()
	_assert_selected("2 3", "a e b", "a2")
	_table.get_column(&"a").commit_edit("text")
	assert_array(_edited_cells).is_equal(["a2", "a3", "b2", "b3"])
	assert_array(_refused_cells).is_equal(["e2", "e3"])
	assert_that(_table.get_cell_value(&"3", &"e")).is_equal(false)
	_assert_selected("2 3", "a e b", "a2")


func _add_slider_column() -> void:
	_table.add_column(SliderColumn.new(&"f"))
	for row in _table.get_displayed_rows():
		_table.set_cell_value(row, &"f", "")


func test_a_value_that_its_own_column_cant_hold_only_goes_in_this_column() -> void:
	_add_slider_column()
	_select("f3", "d2")
	assert_bool(_table.edit_cell(&"3", &"f")).is_true()
	_table.get_column(&"f").commit_edit("text")
	assert_array(_edited_cells).is_equal(["f2", "f3"])
	assert_array(_refused_cells).is_equal(["d2", "d3", "e2", "e3"])


func test_double_clicking_a_cell_of_a_block_edits_it_alone() -> void:
	_add_slider_column()
	_table.set_active_cell(&"2", &"d")
	for _step in 2:
		_press_key(KEY_RIGHT, KEY_MASK_SHIFT)
	_assert_selected("2", "d e f", "d2")
	_click("f2")
	_assert_selected("2", "d e f", "f2")
	_click("f2")
	_assert_selected("2", "f", "f2")
	_table.get_column(&"f").commit_edit("text")
	assert_array(_edited_cells).is_equal(["f2"])
	assert_array(_refused_cells).is_empty()


func test_a_cell_out_of_the_selected_columns_is_edited_alone() -> void:
	_select("c3", "b2")
	_press_key(KEY_RIGHT, KEY_MASK_CMD_OR_CTRL)
	_table.edit_cell(&"3", &"d")
	_table.get_column(&"d").commit_edit("text")
	_table.reset_cells()
	assert_array(_edited_cells).is_equal(["d3", "d3"])
	_assert_selected("2 3", "b c", "d3")


func test_a_column_that_handles_its_input_edits_the_selected_cells() -> void:
	_select("e3", "e2")
	_press_key(KEY_ENTER)
	assert_array(_edited_cells).is_equal(["e2", "e3"])

	_edited_cells.clear()
	_select("d2", "e3")
	_click("e2")
	assert_array(_edited_cells).is_equal(["e2", "e3"])
	assert_array(_refused_cells).is_equal(["d2", "d3"])
	_assert_selected("2 3", "d e", "e2")

	# A click out of the selected columns edits the same rows.
	_edited_cells.clear()
	_refused_cells.clear()
	_select("a2", "b3")
	_click("e2")
	assert_array(_edited_cells).is_equal(["e2", "e3"])
	assert_array(_refused_cells).is_empty()
	_assert_selected("2 3", "e", "e2")

	_edited_cells.clear()
	_click("e5")
	assert_array(_edited_cells).is_equal(["e5"])
	_assert_selected("5", "e", "e5")
