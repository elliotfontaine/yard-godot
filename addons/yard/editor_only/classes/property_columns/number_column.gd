# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/numeric_column.gd"
## Integer and float columns, edited as text in a LineEdit.


static func matches(column: PropertyColumn) -> bool:
	return column.type in [TYPE_INT, TYPE_FLOAT]


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	if value == null:
		return
	draw_number_with_suffix(
		rect,
		get_number_text(value),
		get_suffix(),
		resolve_text_color(),
		resolve_font(),
	)


func _get_sort_key(value: Variant) -> Variant:
	return float(value)


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	return _create_line_edit(get_number_text(value), value)


func _can_hold(value: Variant) -> bool:
	# An int suits a float too, but would be read as radians in a column that shows degrees.
	if typeof(value) != type and (value is not int or shows_radians_as_degrees()):
		return false
	if property_hint != PROPERTY_HINT_RANGE:
		return true
	var number := to_displayed_number(value)
	var range_config := get_range_config()
	return (
		(number >= range_config.min or range_config.or_less)
		and (number <= range_config.max or range_config.or_greater)
	)


func _get_copied_text(value: Variant) -> String:
	return get_number_text(value)


## Text that isn't a number stands for none, so the edit is canceled.
func _parse_text(text: String) -> Variant:
	if not text.is_valid_float():
		return null
	return type_convert(from_displayed_number(snap_number(text.to_float())), type)


## A number as its cell and its editor show it: floats with as many decimals as their step has, in
## degrees for radians shown as degrees.
func get_number_text(value: Variant) -> String:
	if value == null:
		return ""
	if type == TYPE_FLOAT:
		return format_number(to_displayed_number(value))
	return str(value)
