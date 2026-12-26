# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd"
## Number, vector and other math type columns, which follow the inspector's range, step and
## suffix hints.

## As in the inspector's EditorSpinSlider: a thin space separates a number from its suffix,
## drawn at this opacity.
const SUFFIX_SEPARATOR := "\u2009"
const SUFFIX_ALPHA := 0.4
## The types made of integers, which the inspector steps by 1 by default.
const INTEGER_TYPES: Array[Variant.Type] = [
	TYPE_INT,
	TYPE_VECTOR2I,
	TYPE_VECTOR3I,
	TYPE_VECTOR4I,
	TYPE_RECT2I,
]


## Draws a number followed by its suffix, dimmed as in the inspector. When both don't fit, the
## number is drawn alone, cut short like any text. The arguments after [param suffix] are those of
## DataTableColumn.draw_text().
static func draw_number_with_suffix(
	column: PropertyColumn,
	rect: Rect2,
	number_text: String,
	suffix: String,
	color := Color.TRANSPARENT,
	font: Font = null,
	text_alignment := -1,
) -> void:
	if suffix.is_empty():
		column.draw_text(rect, number_text, color, font, text_alignment)
		return
	var table := column.get_table()
	var measured_font := font if font else table.font
	var suffix_text := SUFFIX_SEPARATOR + suffix
	var number_width := measured_font \
			.get_string_size(number_text, HORIZONTAL_ALIGNMENT_LEFT, -1, table.font_size) \
			.x
	var suffix_width := measured_font \
			.get_string_size(suffix_text, HORIZONTAL_ALIGNMENT_LEFT, -1, table.font_size) \
			.x
	if number_width + suffix_width > rect.size.x - table.cell_margin * 2:
		column.draw_text(rect, number_text, color, font, text_alignment)
		return

	var suffix_color := _get_suffix_color(color if color.a > 0.0 else table.font_color)
	var alignment := column.alignment as int if text_alignment == -1 else text_alignment
	if alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		var suffix_x := column \
				.draw_text(rect, suffix_text, suffix_color, font, alignment) \
				.position.x
		var number_rect := rect.grow_side(SIDE_RIGHT, suffix_x - rect.end.x)
		column.draw_text(number_rect, number_text, color, font, alignment)
		return
	if alignment == HORIZONTAL_ALIGNMENT_CENTER:
		rect = rect.grow_side(SIDE_LEFT, (number_width + suffix_width - rect.size.x) / 2.0)
	var number_end := column \
			.draw_text(rect, number_text, color, font, HORIZONTAL_ALIGNMENT_LEFT) \
			.end.x
	var suffix_rect := rect.grow_side(SIDE_LEFT, rect.position.x - number_end)
	column.draw_text(suffix_rect, suffix_text, suffix_color, font, HORIZONTAL_ALIGNMENT_LEFT)


## The range the inspector gives a numeric column: the range hint's bounds and flags,
## and its step, else the editor's default float step (1 for integers).
static func get_range_config(column: PropertyColumn) -> Dictionary:
	return column.get_cached(
		&"range_config",
		func() -> Dictionary:
			var hint_elements := PackedStringArray()
			if column.property_hint == PROPERTY_HINT_RANGE:
				hint_elements = column.hint_string.split(",", false)
			var step := 1.0
			if hint_elements.size() > 2 and hint_elements[2].is_valid_float():
				step = hint_elements[2].to_float()
			elif column.type not in INTEGER_TYPES:
				step = EditorInterface.get_editor_settings().get_setting(
					"interface/inspector/default_float_step",
				)
			return {
				&"min": hint_elements[0].to_float() if hint_elements.size() > 0 else 0.0,
				&"max": hint_elements[1].to_float() if hint_elements.size() > 1 else 1.0,
				&"step": step,
				&"or_greater": hint_elements.has("or_greater"),
				&"or_less": hint_elements.has("or_less"),
			},
	)


## The suffix the inspector shows after a number or vector component, read from the hint
## string whatever the hint, as the inspector does. "suffix:°C" gives " °C", the last one
## winning. Without it, "degrees" and "radians_as_degrees" give "°".
static func get_suffix(column: PropertyColumn) -> String:
	return _get_number_display(column).suffix


## Whether the inspector shows this column's radians in degrees: a float with the
## "radians_as_degrees" option ("radians" before Godot 4.2). Its range and step are in degrees.
## Other types only get the "°" suffix.
static func shows_radians_as_degrees(column: PropertyColumn) -> bool:
	return column.type == TYPE_FLOAT and _get_number_display(column).radians_as_degrees


## A stored number as the inspector shows it: in degrees for radians shown as degrees.
static func to_displayed_number(value: float, column: PropertyColumn) -> float:
	return rad_to_deg(value) if shows_radians_as_degrees(column) else value


## A number shown by the inspector as it gets stored: in radians for radians shown as degrees.
static func from_displayed_number(value: float, column: PropertyColumn) -> float:
	return deg_to_rad(value) if shows_radians_as_degrees(column) else value


## A number as the inspector stores it: rounded to the step, counted from the range's
## minimum, and kept within the range unless the hint has "or_greater" or "or_less".
## Components of vectors and other math types can go past the range: the inspector only takes
## its step.
static func snap_number(value: float, column: PropertyColumn) -> float:
	var range_config := get_range_config(column)
	if column.property_hint != PROPERTY_HINT_RANGE:
		return snappedf(value, range_config.step)
	value = snappedf(value - range_config.min, range_config.step) + range_config.min
	if column.type not in [TYPE_INT, TYPE_FLOAT]:
		return value
	if not range_config.or_greater:
		value = minf(value, range_config.max)
	if not range_config.or_less:
		value = maxf(value, range_config.min)
	return value


## The stored value with as many decimals as the step has, which hides float noise.
static func format_number(value: float, column: PropertyColumn) -> String:
	return String.num(value, step_decimals(get_range_config(column).step))


static func _get_number_display(column: PropertyColumn) -> Dictionary:
	return column.get_cached(
		&"number_display",
		func() -> Dictionary:
			var suffix := ""
			var radians_as_degrees := false
			var degrees := false
			for element: String in column.hint_string.split(","):
				element = element.strip_edges()
				if element in ["radians_as_degrees", "radians"]:
					radians_as_degrees = true
				elif element == "degrees":
					degrees = true
				elif element.begins_with("suffix:"):
					suffix = " " + element.trim_prefix("suffix:").strip_edges()
			if (radians_as_degrees or degrees) and suffix.is_empty():
				suffix = "°"
			return { &"suffix": suffix, &"radians_as_degrees": radians_as_degrees },
	)


static func _get_suffix_color(text_color: Color) -> Color:
	return Color(text_color, text_color.a * SUFFIX_ALPHA)
