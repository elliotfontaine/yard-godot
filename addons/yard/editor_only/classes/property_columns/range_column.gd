# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/number_column.gd"
## Number columns with a range hint, drawn as a progress bar. Dragging along the bar sets the value,
## and the editor of numbers types it.

## Motion within this distance of the press is a click, not a drag. Matches the double-click
## tolerance of the table.
const DRAG_DEAD_ZONE := 5.0

var _press_position := Vector2.ZERO
var _is_dragging := false


static func matches(column: PropertyColumn) -> bool:
	return column.type in [TYPE_FLOAT, TYPE_INT] and column.property_hint == PROPERTY_HINT_RANGE


func _draw_cell(canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var table := get_table()
	var font := table.get_font()
	var font_size := table.get_font_size()
	var cell_value := to_displayed_number(value)
	var range_config := get_range_config()
	var progress := inverse_lerp(range_config.min, range_config.max, cell_value)
	var progress_color := _get_interpolated_three_colors(
		table.get_theme_color(&"axis_x_color", &"Editor"),
		table.get_theme_color(&"executing_line_color", &"CodeEdit"),
		table.get_theme_color(&"success_color", &"Editor"),
		progress,
	)
	if read_only:
		progress_color = table.get_font_readonly_color()

	var scale := EditorInterface.get_editor_scale()
	var bar := rect.grow(-2.0 * scale)
	var fill := Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y))

	var suffix := get_suffix()
	var display_text := _trim_to_width(
		format_number(cell_value) + (SUFFIX_SEPARATOR + suffix if suffix else ""),
		font,
		font_size,
		rect.size.x,
	)
	var text_width := font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var text_position := Vector2(
		rect.position.x + (rect.size.x - text_width) / 2.0,
		get_text_baseline_y(font, font_size, rect.position.y, rect.size.y),
	)
	var covered_text := ""
	if fill.size.x > 0.0:
		var covered_width := fill.end.x - text_position.x
		covered_text = _get_covered_text(display_text, font, font_size, covered_width)

	canvas.draw_rect(bar, table.get_theme_color(&"background", &"Editor"))
	canvas.draw_string(
		font,
		text_position,
		display_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		resolve_text_color(table.get_font_color()),
	)
	canvas.draw_rect(fill, progress_color)
	if not covered_text.is_empty():
		@warning_ignore("integer_division")
		canvas.draw_string_outline(
			font,
			text_position,
			covered_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			font_size / 3,
			progress_color,
		)
		canvas.draw_string(
			font,
			text_position,
			covered_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color.BLACK,
		)
	var border_color := table.get_theme_color(&"extra_border_color_2", &"Editor")
	_draw_border(canvas, bar, border_color, scale)


func _get_tooltip(_row: StringName, _value: Variant) -> String:
	return ""


## A press starts a drag, which moves the value once the mouse leaves the dead zone. The release
## commits the value the drag reached.
func _cell_input(event: InputEvent, rect: Rect2, _row: StringName, value: Variant) -> bool:
	var mouse_button := event as InputEventMouseButton
	if mouse_button and mouse_button.button_index == MOUSE_BUTTON_LEFT:
		if mouse_button.pressed:
			_press_position = mouse_button.position
			_is_dragging = false
		elif _is_dragging:
			commit_edit(value)
		return true

	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not _is_dragging and motion.position.distance_to(_press_position) < DRAG_DEAD_ZONE:
			return false
		var dragged_value: Variant = _compute_drag_value(motion.position.x, rect)
		if dragged_value == null:
			return false
		_is_dragging = true
		preview_edit(dragged_value)
		return true
	return false


## The value at [param mouse_x] along the bar of the cell at [param rect], or null if the cell is
## too narrow for a bar.
func _compute_drag_value(mouse_x: float, rect: Rect2) -> Variant:
	var margin := 4.0
	var bar_x := rect.position.x + margin
	var bar_width := rect.size.x - margin * 2.0
	if bar_width <= 0:
		return null
	var range_config := get_range_config()
	var weight := (mouse_x - bar_x) / bar_width
	var number := snap_number(lerpf(range_config.min, range_config.max, weight))
	return type_convert(from_displayed_number(number), type)


# Made of filled rects, as an unfilled one is slow to draw: it creates a buffer on the GPU.
static func _draw_border(canvas: CanvasItem, rect: Rect2, color: Color, thickness: float) -> void:
	var outer := rect.grow(thickness / 2.0)
	var inner := rect.grow(-thickness / 2.0)
	canvas.draw_rect(Rect2(outer.position, Vector2(outer.size.x, thickness)), color)
	canvas.draw_rect(Rect2(outer.position.x, inner.end.y, outer.size.x, thickness), color)
	canvas.draw_rect(Rect2(outer.position.x, inner.position.y, thickness, inner.size.y), color)
	canvas.draw_rect(Rect2(inner.end.x, inner.position.y, thickness, inner.size.y), color)


static func _get_covered_text(text: String, font: Font, size: int, covered_width: float) -> String:
	var count := 0
	while count < text.length():
		var text_size := font.get_string_size(text.left(count), HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		if text_size.x >= covered_width:
			break
		count += 1
	return text.left(count)


static func _trim_to_width(text: String, font: Font, font_size: int, max_width: float) -> String:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	if text_size.x <= max_width:
		return text

	var ellipsis := "..."
	var ellipsis_width := font.get_string_size(ellipsis, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var max_text_width := max_width - ellipsis_width
	if max_text_width <= 0:
		return ellipsis

	var truncated_text := ""
	for i in range(text.length()):
		var test_text := text.substr(0, i + 1)
		var test_width := font \
				.get_string_size(test_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) \
				.x
		if test_width > max_text_width:
			break
		truncated_text = test_text
	return truncated_text + ellipsis


static func _get_interpolated_three_colors(
	start_color: Color,
	mid_color: Color,
	end_color: Color,
	progress: float,
) -> Color:
	var clamped_progress := clampf(progress, 0.0, 1.0)
	if clamped_progress <= 0.5:
		return start_color.lerp(mid_color, clamped_progress * 2.0)
	return mid_color.lerp(end_color, (clamped_progress - 0.5) * 2.0)
