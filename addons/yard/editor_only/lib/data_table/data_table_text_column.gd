# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "./data_table_column.gd"
## A [DataTable] column that displays text and edits it in a [LineEdit].
##
## Cells display the text returned by [method DataTableColumn._get_text]. The user edits a cell by
## double-clicking it, or by pressing [code]ui_accept[/code] while it is active. [kbd]Enter[/kbd]
## saves the text, and so does a click elsewhere if the text has changed. [kbd]Escape[/kbd] cancels
## the edit.
## [br][br]
## [b]Note:[/b] An edit saves a [String], whatever the type of the previous value. So does a paste,
## which accepts any text.

## Text displayed in the cells whose text is empty, and in the empty [LineEdit]. It uses the
## [theme_item LineEdit.font_placeholder_color] of the theme of the table.
@export var placeholder_text: String = "":
	set(value):
		placeholder_text = value
		emit_changed()


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var text := _get_text(value)
	if text.is_empty() and placeholder_text:
		var color := get_table().get_theme_color(&"font_placeholder_color", &"LineEdit")
		draw_text(rect, placeholder_text, color)
	else:
		draw_text(rect, text)


func _create_editor(_row: StringName, value: Variant) -> Node:
	var line_edit := LineEdit.new()
	var text := _get_text(value)
	line_edit.text = text
	line_edit.placeholder_text = placeholder_text
	line_edit.alignment = alignment
	line_edit.text_submitted.connect(commit_edit)
	line_edit.focus_exited.connect(
		func() -> void:
			if line_edit.text == text:
				cancel_edit()
			else:
				commit_edit(line_edit.text)
	)
	line_edit.gui_input.connect(
		func(event: InputEvent) -> void:
			if event.is_action_pressed(&"ui_cancel"):
				line_edit.accept_event()
				cancel_edit()
	)
	return line_edit


func _can_hold(value: Variant) -> bool:
	return value is String


func _parse_text(text: String) -> Variant:
	return text


## Covers the cell with the [LineEdit], which takes the focus with its text selected.
func _open_editor(editor: Node, rect: Rect2) -> void:
	super(editor, rect)
	(editor as LineEdit).select_all()
