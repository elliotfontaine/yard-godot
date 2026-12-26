# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd"
## Boolean columns: a checkbox icon, toggled by a direct click or Enter, with
## no separate cell editor.


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_BOOL


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
) -> void:
	if value is not bool:
		super(canvas, rect, value, column)
		return
	var icon := _get_checkbox_icon(column.get_table(), value as bool, column.read_only)
	if icon:
		column.draw_icon(_get_centered_icon_rect(rect, icon), icon)


static func suppresses_tooltip() -> bool:
	return true


static func get_sort_key(value: Variant, _column: PropertyColumn) -> Variant:
	return 1 if bool(value) else 0


static func handle_input(
	event: InputEvent,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
	_state: Dictionary,
) -> Dictionary:
	var is_click: bool = (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	)
	var is_ui_accept := event.is_action_pressed(&"ui_accept")
	if not (is_click or is_ui_accept):
		return { }
	if is_click:
		var icon := _get_checkbox_icon(column.get_table(), true, false)
		if icon == null or not _get_centered_icon_rect(rect, icon).has_point(event.position):
			return { }
	return { &"value": not bool(value), &"commit": true }


static func _get_checkbox_icon(table: Control, is_checked: bool, read_only: bool) -> Texture2D:
	if not table:
		return null
	var icon_name := &"checked" if is_checked else &"unchecked"
	if read_only:
		icon_name = &"checked_disabled" if is_checked else &"unchecked_disabled"
	return table.get_theme_icon(icon_name, &"CheckBox")


static func _get_centered_icon_rect(rect: Rect2, icon: Texture2D) -> Rect2:
	return Rect2(rect.get_center() - icon.get_size() / 2.0, icon.get_size())
