# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/numeric_cell_type.gd"
## Integer and float columns. Shares the LineEdit editor with StringCellType via
## TextCellType, but parses the committed text back into an int or float.

const TextCellType := Namespace.TextCellType


static func matches(column: ColumnConfig) -> bool:
	return column.type in [TYPE_INT, TYPE_FLOAT]


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value == null:
		return
	draw_number_with_suffix(
		canvas,
		rect,
		str(_get_text(value, column)),
		get_suffix(column),
		resolve_font(column, style.font),
		style.font_size,
		column.h_alignment,
		resolve_text_color(column, style),
	)


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	return float(value)


static func has_editor() -> bool:
	return true


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	return TextCellType.create_editor(owner, rect, _get_text(value, column), column, on_finished)


static func read_editor_value(editor: Node, column: ColumnConfig) -> Variant:
	var line_edit: LineEdit = editor
	var text := line_edit.text
	if not text.is_valid_float():
		return null
	var number := from_displayed_number(snap_number(text.to_float(), column), column)
	return type_convert(number, column.type)


## Floats show as many decimals as their step has, in degrees for radians shown as degrees.
static func _get_text(value: Variant, column: ColumnConfig) -> Variant:
	if column.type == TYPE_FLOAT and value != null:
		return format_number(to_displayed_number(value, column), column)
	return value
