# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/text_column.gd"
## StringName columns, which show an ampersand (&) before the value.

const PropertyColumn := Namespace.PropertyColumn

const AMPERSAND_CHAR := "&"


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_STRING_NAME


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var table := get_table()
	var ampersand_color := table.get_theme_color(&"readonly_color", &"EditorProperty")
	var ampersand_rect := draw_text(rect, AMPERSAND_CHAR, ampersand_color, resolve_font())
	if not ampersand_rect.has_area():
		return
	var gap := table.cell_margin / 2.0
	var text_rect := rect.grow_side(SIDE_LEFT, rect.position.x - ampersand_rect.end.x - gap)
	draw_text_or_placeholder(text_rect, str(value) if value != null else "")
