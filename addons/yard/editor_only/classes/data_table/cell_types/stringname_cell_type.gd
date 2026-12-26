# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/text_cell_type.gd"
## As for the String cell type, value parsing (raw text, as-is) comes from TextCellType.
## Additionally, it shows the ampersand (&) before the value.

const AMPERSAND_CHAR := "&"


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_STRING_NAME


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
) -> void:
	var table := column.get_table()
	var ampersand_color: Color = table.get_theme_color(&"readonly_color", &"EditorProperty")
	var ampersand_rect := column.draw_text(
		rect,
		AMPERSAND_CHAR,
		ampersand_color,
		resolve_font(column),
	)
	if not ampersand_rect.has_area():
		return
	var gap := table.cell_margin / 2.0
	var text_rect := rect.grow_side(SIDE_LEFT, rect.position.x - ampersand_rect.end.x - gap)
	draw_text_or_placeholder(canvas, text_rect, value as String, column)
