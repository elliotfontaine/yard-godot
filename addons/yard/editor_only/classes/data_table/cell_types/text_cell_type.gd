# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd"
## LineEdit editor shared by StringCellType, StringNameCellType and NumberCellType. Not used
## directly as a handler.


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	draw_text_or_placeholder(canvas, rect, str(value) if value != null else "", column, style)


## Draws the text, or when it's empty, the placeholder in the color a LineEdit gives it.
static func draw_text_or_placeholder(
	canvas: CanvasItem,
	rect: Rect2,
	text: String,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	var color := resolve_text_color(column, style)
	var placeholder := get_placeholder(column)
	var font := resolve_font(column, style.font)
	if text.is_empty() and placeholder:
		text = placeholder
		color = canvas.get_theme_color(&"font_placeholder_color", &"LineEdit")
	draw_text(canvas, rect, text, font, style.font_size, column.h_alignment, color)


static func has_editor() -> bool:
	return true


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	var editor := LineEdit.new()
	owner.add_child(editor)
	editor.position = rect.position
	editor.size = rect.size
	editor.text = str(value) if value != null else ""
	editor.placeholder_text = get_placeholder(column)
	editor.alignment = column.h_alignment
	editor.text_submitted.connect(
		func(_text: String) -> void:
			on_finished.call(true),
	)
	editor.focus_exited.connect(
		func() -> void:
			on_finished.call(true),
	)
	editor.editing_toggled.connect(
		func(toggled_on: bool) -> void:
			if not toggled_on:
				on_finished.call(true),
	)
	editor.grab_focus()
	editor.select_all()
	return editor


static func read_editor_value(editor: Node, _column: ColumnConfig) -> Variant:
	var line_edit: LineEdit = editor
	return line_edit.text


## The text @export_placeholder gives an empty field. The inspector only shows it for a String
## or a StringName.
static func get_placeholder(column: ColumnConfig) -> String:
	if (
		column.property_hint == PROPERTY_HINT_PLACEHOLDER_TEXT
		and column.type in [TYPE_STRING, TYPE_STRING_NAME]
	):
		return column.hint_string
	return ""
