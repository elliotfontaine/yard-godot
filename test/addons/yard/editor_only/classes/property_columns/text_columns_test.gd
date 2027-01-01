# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Text columns: their placeholder, and their editors in a table.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
const TextColumn := Namespace.TextColumn
const MultilineColumn := Namespace.MultilineColumn

var _table: DataTable


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor.
func _edit(column: PropertyColumn, value: Variant) -> Node:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })
	_table.edit_cell(&"row", column.id)
	return _table._editor


func _press_key(keycode: Key, is_shift := false, is_echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.shift_pressed = is_shift
	event.echo = is_echo
	event.pressed = true
	get_viewport().push_input(event)


func test_placeholder_only_applies_to_strings_like_the_inspector() -> void:
	var column: TextColumn = _column(TYPE_STRING, PROPERTY_HINT_PLACEHOLDER_TEXT, "Name")
	assert_str(column.get_placeholder()).is_equal("Name")
	column = _column(TYPE_STRING_NAME, PROPERTY_HINT_PLACEHOLDER_TEXT, "Id")
	assert_str(column.get_placeholder()).is_equal("Id")
	column = _column(TYPE_STRING, PROPERTY_HINT_NONE, "Name")
	assert_str(column.get_placeholder()).is_empty()
	column = TextColumn.new(&"column", "", TYPE_INT)
	column.property_hint = PROPERTY_HINT_PLACEHOLDER_TEXT
	column.hint_string = "0"
	assert_str(column.get_placeholder()).is_empty()


func test_text_editor_shows_the_placeholder_and_commits_the_type_of_the_column() -> void:
	var line_edit: LineEdit = _edit(
		_column(TYPE_STRING_NAME, PROPERTY_HINT_PLACEHOLDER_TEXT, "Id"),
		&"",
	)
	assert_str(line_edit.placeholder_text).is_equal("Id")
	assert_str(line_edit.text).is_empty()
	assert_that(line_edit.position).is_equal(_table.get_cell_rect(&"row", &"column").position)
	line_edit.text = "potion"
	line_edit.text_submitted.emit(line_edit.text)
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(&"potion")
	assert_int(typeof(_table.get_cell_value(&"row", &"column"))).is_equal(TYPE_STRING_NAME)


func test_text_editor_commits_when_the_focus_leaves_it() -> void:
	var line_edit: LineEdit = _edit(_column(TYPE_STRING), "Potion")
	assert_str(line_edit.text).is_equal("Potion")
	assert_bool(line_edit.has_focus()).is_true()
	line_edit.text = "Elixir"
	line_edit.release_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("Elixir")


func test_escape_cancels_the_text_editor() -> void:
	var line_edit: LineEdit = _edit(_column(TYPE_STRING), "Potion")
	line_edit.text = "Elixir"
	_press_key(KEY_ESCAPE)
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("Potion")


func test_multiline_editor_opens_from_the_cell_and_commits_when_the_focus_leaves_it() -> void:
	var text_edit: TextEdit = _edit(_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), "a\nb")
	var cell := _table.get_cell_rect(&"row", &"column")
	assert_that(text_edit.position).is_equal(cell.position)
	assert_float(text_edit.size.y).is_equal(cell.size.y * MultilineColumn.EDITOR_HEIGHT)
	text_edit.insert_text("x", 0, 0)
	text_edit.release_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("xa\nb")


func test_leaving_the_multiline_editor_unchanged_keeps_the_carriage_returns_it_drops() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT)
	var text_edit: TextEdit = _edit(column, "a\r\nb")
	assert_str(text_edit.text).is_equal("a\nb")
	text_edit.release_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("a\r\nb")


func test_enter_commits_the_multiline_editor_and_shift_enter_adds_a_line() -> void:
	var text_edit: TextEdit = _edit(_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), "ab")
	# As when the Enter that opened the editor is held down.
	_press_key(KEY_ENTER, false, true)
	assert_bool(_table.is_editing()).is_true()
	assert_str(text_edit.text).is_equal("ab")

	text_edit.deselect()
	text_edit.set_caret_column(1)
	_press_key(KEY_ENTER, true)
	assert_bool(_table.is_editing()).is_true()
	assert_str(text_edit.text).is_equal("a\nb")
	_press_key(KEY_ENTER)
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("a\nb")


func test_escape_cancels_the_multiline_editor() -> void:
	var text_edit: TextEdit = _edit(_column(TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT), "a\nb")
	text_edit.insert_text("x", 0, 0)
	_press_key(KEY_ESCAPE)
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_cell_value(&"row", &"column")).is_equal("a\nb")
