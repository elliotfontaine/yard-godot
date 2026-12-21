# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/text_cell_type.gd"
## Integer and float columns. Shares the LineEdit editor with StringCellType via
## TextCellType, but parses the committed text back into an int or float.


static func matches(column: ColumnConfig) -> bool:
	return column.type in [TYPE_INT, TYPE_FLOAT]


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	super(canvas, rect, _get_text(value, column), column, style)


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	return float(value)


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	return super(owner, rect, _get_text(value, column), column, on_finished)


static func read_editor_value(editor: Node, column: ColumnConfig) -> Variant:
	var line_edit: LineEdit = editor
	var text := line_edit.text
	if not text.is_valid_float():
		return null
	return type_convert(snap_number(text.to_float(), column), column.type)


## Floats show as many decimals as their step has.
static func _get_text(value: Variant, column: ColumnConfig) -> Variant:
	if column.type == TYPE_FLOAT and value != null:
		return format_number(value, column)
	return value
