# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The shipped text column: its text, its placeholder and its LineEdit.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)
const DataTableTextColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_text_column.gd"
)

var _table: DataTable
var _column: RecordedTextColumn
var _edits: Array = []


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	_column = RecordedTextColumn.new(&"name", "Name")
	var columns: Array[DataTableColumn] = [_column]
	_table.columns = columns
	_table.set_rows({ &"sword": { &"name": "Sword" }, &"price": { &"name": 5 } })
	_edits = []
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edits.append([edit.row, edit.old_value, edit.new_value])
	)


func _edit(row: StringName) -> LineEdit:
	_table.edit_cell(row, &"name")
	return _table._editor


func _press(at_position: Vector2, button_index: MouseButton) -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at_position
		event.global_position = at_position
		event.button_index = button_index
		event.pressed = is_pressed
		get_viewport().push_input(event)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func test_empty_cells_show_the_placeholder_in_its_color() -> void:
	_column.placeholder_text = "Unnamed"
	_table.set_rows({ &"empty": { &"name": "" }, &"null": { &"name": null } })
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var placeholder_color := _table.get_theme_color(&"font_placeholder_color", &"LineEdit")
	assert_array(_column.drawn_texts) \
			.contains([["Unnamed", placeholder_color]]) \
			.not_contains([["", Color.TRANSPARENT]])


func test_the_editor_shows_the_text_and_the_placeholder() -> void:
	_column.placeholder_text = "Unnamed"
	_column.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line_edit := _edit(&"sword")
	assert_str(line_edit.text).is_equal("Sword")
	assert_str(line_edit.placeholder_text).is_equal("Unnamed")
	assert_int(line_edit.alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_bool(line_edit.has_focus()).is_true()
	assert_vector(line_edit.position).is_equal(_table.get_cell_rect(&"sword", &"name").position)


func test_enter_saves_the_text_as_a_string() -> void:
	var line_edit := _edit(&"price")
	assert_str(line_edit.text).is_equal("5")
	line_edit.text = "7"
	line_edit.text_submitted.emit(line_edit.text)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[&"price", 5, "7"]])


func test_a_click_elsewhere_saves_the_text() -> void:
	var line_edit := _edit(&"sword")
	line_edit.text = "Saber"
	_table.grab_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[&"sword", "Sword", "Saber"]])


func test_a_click_elsewhere_saves_nothing_if_the_text_is_unchanged() -> void:
	assert_str(_edit(&"price").text).is_equal("5")
	_table.grab_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()


func test_a_right_click_on_a_header_or_a_cell_saves_the_text() -> void:
	_edit(&"sword").text = "Saber"
	_press(_table.get_header_rect(&"name").get_center(), MOUSE_BUTTON_RIGHT)
	assert_bool(_table.is_editing()).is_false()
	_edit(&"sword").text = "Rapier"
	_press(_table.get_cell_rect(&"price", &"name").get_center(), MOUSE_BUTTON_RIGHT)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[&"sword", "Sword", "Saber"], [&"sword", "Saber", "Rapier"]])


func test_the_scroll_bar_saves_the_text_and_the_wheel_keeps_the_edit_going() -> void:
	var rows: Dictionary[StringName, Dictionary] = { }
	for i in 50:
		rows["row_%d" % i] = { &"name": "Sword" }
	_table.set_rows(rows)
	await get_tree().process_frame
	_edit(&"row_1").text = "Saber"
	_press(_table.get_cell_rect(&"row_3", &"name").get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	assert_bool(_table.is_editing()).is_true()
	var scroll_bar := _table.get_v_scroll_bar()
	_press(scroll_bar.global_position + scroll_bar.size * Vector2(0.5, 0.9), MOUSE_BUTTON_LEFT)
	assert_float(_table.scroll_vertical).is_greater(0.0)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[&"row_1", "Sword", "Saber"]])


func test_escape_cancels_the_edit() -> void:
	var line_edit := _edit(&"sword")
	line_edit.text = "Saber"
	get_viewport().push_input(_key(KEY_ESCAPE))
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")


func test_the_arrows_work_right_after_enter_or_escape() -> void:
	for keycode: Key in [KEY_ENTER, KEY_ESCAPE]:
		_edit(&"sword")
		get_viewport().push_input(_key(keycode))
		assert_bool(_table.has_focus()).is_true()
		get_viewport().push_input(_key(KEY_DOWN))
		assert_str(_table.get_active_row()).is_equal("price")


func test_only_strings_can_be_held() -> void:
	assert_bool(_column._can_hold("Axe")).is_true()
	assert_bool(_column._can_hold(5)).is_false()
	assert_bool(_column._can_hold(null)).is_false()


func test_setting_the_placeholder_text_emits_changed() -> void:
	var emitted := { "count": 0 }
	_column.changed.connect(func() -> void: emitted.count += 1)
	_column.placeholder_text = "Empty"
	assert_int(emitted.count).is_equal(1)


## Records the text it draws, and its color.
class RecordedTextColumn extends DataTableTextColumn:
	var drawn_texts: Array = []


	func draw_text(
		rect: Rect2,
		text: String,
		color: Color = Color.TRANSPARENT,
		font: Font = null,
		text_alignment: int = -1,
	) -> Rect2:
		drawn_texts.append([text, color])
		return super(rect, text, color, font, text_alignment)
