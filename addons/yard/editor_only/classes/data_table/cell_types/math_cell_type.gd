# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/numeric_cell_type.gd"
## Vector columns, drawn component by component, side by side, each after its axis label as
## in the inspector.

const COMPONENT_COUNTS: Dictionary[Variant.Type, int] = {
	TYPE_VECTOR2: 2,
	TYPE_VECTOR2I: 2,
	TYPE_VECTOR3: 3,
	TYPE_VECTOR3I: 3,
	TYPE_VECTOR4: 4,
	TYPE_VECTOR4I: 4,
}
const AXES: Array[String] = ["x", "y", "z", "w"]


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value == null:
		return
	var count := _get_count(column)
	var font := resolve_font(column, style.font)
	for i: int in count:
		var slot := _get_slot_rect(rect, i, count)
		var axis: String = AXES[i]
		draw_text(
			canvas,
			slot,
			axis,
			font,
			style.font_size,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_text_color(column, style, _get_axis_color(canvas, axis)),
		)
		draw_number_with_suffix(
			canvas,
			slot.grow_side(SIDE_LEFT, -_get_axis_label_width(axis, font, style.font_size)),
			format_number(value[i], column),
			get_suffix(column),
			font,
			style.font_size,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_text_color(column, style),
		)


static func get_sort_key(value: Variant, column: ColumnConfig) -> Variant:
	var components: Array = []
	for i: int in _get_count(column):
		components.append(value[i])
	return components


static func _get_count(column: ColumnConfig) -> int:
	return COMPONENT_COUNTS[column.type]


## The inspector's vector editors draw their axis labels in this color, at half opacity.
static func _get_axis_color(canvas: CanvasItem, axis: String) -> Color:
	var axis_color: Color = canvas.get_theme_color(StringName("property_color_" + axis), &"Editor")
	return axis_color * Color(1, 1, 1, 0.5)


## Horizontal space the axis label takes at the start of its slot, left margin included.
static func _get_axis_label_width(axis: String, font: Font, font_size: int) -> float:
	var x_margin: int = H_ALIGNMENT_MARGINS[HORIZONTAL_ALIGNMENT_LEFT]
	return x_margin + font.get_string_size(axis, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func _get_slot_rect(rect: Rect2, index: int, count: int) -> Rect2:
	var slot_width := rect.size.x / count
	return Rect2(rect.position.x + slot_width * index, rect.position.y, slot_width, rect.size.y)
