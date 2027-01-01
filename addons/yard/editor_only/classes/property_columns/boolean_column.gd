# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Boolean columns: a checkbox icon, toggled by a direct click or Enter, with no separate cell
## editor.

const PropertyColumn := Namespace.PropertyColumn


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_BOOL


func _draw_cell(canvas: CanvasItem, rect: Rect2, row: StringName, value: Variant) -> void:
	if value is not bool:
		super(canvas, rect, row, value)
		return
	var icon := _get_checkbox_icon(value as bool, read_only)
	if icon:
		draw_icon(_get_centered_icon_rect(rect, icon), icon)


## The checkbox says it all.
func _get_tooltip(_row: StringName, _value: Variant) -> String:
	return ""


func _get_sort_key(value: Variant) -> Variant:
	return 1 if bool(value) else 0


# Spreadsheets write TRUE and FALSE.
func _parse_text(text: String) -> Variant:
	match text.to_lower():
		"true", "1":
			return true
		"false", "0":
			return false
	return null


func _cell_input(event: InputEvent, rect: Rect2, _row: StringName, value: Variant) -> bool:
	var mouse_button := event as InputEventMouseButton
	var is_click := (
		mouse_button != null
		and mouse_button.pressed
		and mouse_button.button_index == MOUSE_BUTTON_LEFT
	)
	if not (is_click or event.is_action_pressed(&"ui_accept")):
		return false
	if is_click:
		var icon := _get_checkbox_icon(true, false)
		if icon == null or not _get_centered_icon_rect(rect, icon).has_point(mouse_button.position):
			return false
	commit_edit(not bool(value))
	return true


func _get_checkbox_icon(is_checked: bool, is_read_only: bool) -> Texture2D:
	var table := get_table()
	if not table:
		return null
	var icon_name := &"checked" if is_checked else &"unchecked"
	if is_read_only:
		icon_name = &"checked_disabled" if is_checked else &"unchecked_disabled"
	return table.get_theme_icon(icon_name, &"CheckBox")


static func _get_centered_icon_rect(rect: Rect2, icon: Texture2D) -> Rect2:
	return Rect2(rect.get_center() - icon.get_size() / 2.0, icon.get_size())
