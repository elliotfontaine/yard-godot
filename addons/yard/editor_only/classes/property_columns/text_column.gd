# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Base class of the columns edited as a line of text, strings and string names. An empty cell shows
## the placeholder of the property, as in the inspector.

const PropertyColumn := Namespace.PropertyColumn


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	draw_text_or_placeholder(rect, str(value) if value != null else "")


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var line_edit := _create_line_edit(str(value) if value != null else "", value)
	line_edit.placeholder_text = get_placeholder()
	return line_edit


## Draws [param text], or when it's empty, the placeholder in the color a LineEdit gives it.
func draw_text_or_placeholder(rect: Rect2, text: String) -> void:
	var color := resolve_text_color()
	var placeholder := get_placeholder()
	if text.is_empty() and placeholder:
		text = placeholder
		color = get_table().get_theme_color(&"font_placeholder_color", &"LineEdit")
	draw_text(rect, text, color, resolve_font())


## The text @export_placeholder gives an empty field. The inspector only shows it for a String
## or a StringName.
func get_placeholder() -> String:
	if property_hint == PROPERTY_HINT_PLACEHOLDER_TEXT and type in [TYPE_STRING, TYPE_STRING_NAME]:
		return hint_string
	return ""
