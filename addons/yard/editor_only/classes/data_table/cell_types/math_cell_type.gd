# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/numeric_cell_type.gd"
## Vectors and the other math types, drawn component by component, side by side, each after
## its label as in the inspector. A matrix has one component per column vector.
## Matrix columns use it as is: they're only drawn, the inspector edits them. VectorCellType
## edits the other types, one field per component.

## Each type's components in the inspector's order, mapped to the axis whose color the
## inspector gives their label.
const COMPONENT_AXES: Dictionary[Variant.Type, Dictionary] = {
	TYPE_VECTOR2: { "x": "x", "y": "y" },
	TYPE_VECTOR2I: { "x": "x", "y": "y" },
	TYPE_VECTOR3: { "x": "x", "y": "y", "z": "z" },
	TYPE_VECTOR3I: { "x": "x", "y": "y", "z": "z" },
	TYPE_VECTOR4: { "x": "x", "y": "y", "z": "z", "w": "w" },
	TYPE_VECTOR4I: { "x": "x", "y": "y", "z": "z", "w": "w" },
	TYPE_RECT2: { "x": "x", "y": "y", "w": "x", "h": "y" },
	TYPE_RECT2I: { "x": "x", "y": "y", "w": "x", "h": "y" },
	TYPE_QUATERNION: { "x": "x", "y": "y", "z": "z", "w": "w" },
	TYPE_PLANE: { "x": "x", "y": "y", "z": "z", "d": "w" },
	TYPE_AABB: { "x": "x", "y": "y", "z": "z", "w": "x", "h": "y", "d": "z" },
	TYPE_TRANSFORM2D: { "x": "x", "y": "y", "o": "w" },
	TYPE_BASIS: { "x": "x", "y": "y", "z": "z" },
	TYPE_TRANSFORM3D: { "x": "x", "y": "y", "z": "z", "o": "w" },
	TYPE_PROJECTION: { "x": "x", "y": "y", "z": "z", "w": "w" },
}
## The types whose components are column vectors: each slot merges several fields of the
## inspector into one vector, which a field can't edit.
const MATRIX_TYPES: Array[Variant.Type] = [
	TYPE_TRANSFORM2D,
	TYPE_BASIS,
	TYPE_TRANSFORM3D,
	TYPE_PROJECTION,
]
## The types whose suffix the inspector only shows after their last component: a plane's
## distance and a transform's origin.
const LAST_COMPONENT_SUFFIX_TYPES: Array[Variant.Type] = [
	TYPE_PLANE,
	TYPE_TRANSFORM2D,
	TYPE_TRANSFORM3D,
]


static func matches(column: ColumnConfig) -> bool:
	return column.type in MATRIX_TYPES


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	var components := get_components(value, column)
	var labels := get_labels(column)
	var font := resolve_font(column, style.font)
	for i: int in components.size():
		var slot := _get_slot_rect(rect, i, components.size())
		var label: String = labels[i]
		draw_text(
			canvas,
			slot,
			label,
			font,
			style.font_size,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_text_color(column, style, _get_label_color(canvas, column, i)),
		)
		draw_number_with_suffix(
			canvas,
			slot.grow_side(SIDE_LEFT, -_get_label_width(label, font, style.font_size)),
			format_component(components[i], column),
			get_component_suffix(column, i),
			font,
			style.font_size,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_text_color(column, style),
		)


## One line per component, as Godot prints it: the cell can't always show all the numbers.
static func get_tooltip(value: Variant, column: ColumnConfig) -> String:
	var labels := get_labels(column)
	var lines := PackedStringArray()
	var components := get_components(value, column)
	for i: int in components.size():
		lines.append("%s: %s" % [labels[i], components[i]])
	return "\n".join(lines)


static func get_sort_key(value: Variant, column: ColumnConfig) -> Variant:
	return get_components(value, column)


## The labels of the column's components, as the inspector shows them.
static func get_labels(column: ColumnConfig) -> Array:
	return COMPONENT_AXES[column.type].keys()


## The value's components, in the inspector's order: numbers, or column vectors for a matrix.
## Empty when the value isn't of the column's type, as when it's null.
static func get_components(value: Variant, column: ColumnConfig) -> Array:
	if typeof(value) != column.type:
		return []
	match column.type:
		TYPE_RECT2, TYPE_RECT2I:
			return [value.position.x, value.position.y, value.size.x, value.size.y]
		TYPE_PLANE:
			return [value.x, value.y, value.z, value.d]
		TYPE_AABB:
			return [
				value.position.x,
				value.position.y,
				value.position.z,
				value.size.x,
				value.size.y,
				value.size.z,
			]
		TYPE_TRANSFORM2D:
			return [value.x, value.y, value.origin]
		TYPE_BASIS:
			return [value.x, value.y, value.z]
		TYPE_TRANSFORM3D:
			return [value.basis.x, value.basis.y, value.basis.z, value.origin]
		TYPE_PROJECTION:
			return [value.x, value.y, value.z, value.w]
	# Vectors and quaternions index their components.
	var components := []
	for i: int in COMPONENT_AXES[column.type].size():
		components.append(value[i])
	return components


## A component as its cell shows it: a number with as many decimals as the step has, or the
## numbers of a matrix's column vector.
static func format_component(component: Variant, column: ColumnConfig) -> String:
	var component_type := typeof(component) as Variant.Type
	if component_type in [TYPE_INT, TYPE_FLOAT]:
		return format_number(component, column)
	var numbers := PackedStringArray()
	for i: int in COMPONENT_AXES[component_type].size():
		numbers.append(format_number(component[i], column))
	return ", ".join(numbers)


## The suffix after a component: the hint's, which some types only show after their last one.
static func get_component_suffix(column: ColumnConfig, index: int) -> String:
	if column.type in LAST_COMPONENT_SUFFIX_TYPES and index < get_labels(column).size() - 1:
		return ""
	return get_suffix(column)


## The inspector draws a component's label in its axis color, at half opacity.
static func _get_label_color(canvas: CanvasItem, column: ColumnConfig, index: int) -> Color:
	var axis: String = COMPONENT_AXES[column.type].values()[index]
	var axis_color: Color = canvas.get_theme_color(StringName("property_color_" + axis), &"Editor")
	return axis_color * Color(1, 1, 1, 0.5)


## Horizontal space a label takes at the start of its slot, left margin included.
static func _get_label_width(label: String, font: Font, font_size: int) -> float:
	var x_margin: int = H_ALIGNMENT_MARGINS[HORIZONTAL_ALIGNMENT_LEFT]
	return x_margin + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func _get_slot_rect(rect: Rect2, index: int, count: int) -> Rect2:
	var slot_width := rect.size.x / count
	return Rect2(rect.position.x + slot_width * index, rect.position.y, slot_width, rect.size.y)
