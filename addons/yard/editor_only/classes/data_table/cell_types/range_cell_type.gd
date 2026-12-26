# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/numeric_cell_type.gd"
## Range/progress-bar columns (numeric type + PROPERTY_HINT_RANGE). Has no editor
## of its own; PropertyColumn.get_editor_cell_type() falls back to NumberCellType's
## editor when a range cell is double-clicked. Drag-to-adjust is the main
## interaction.

# Motion within this distance of the press is a click, not a drag. Matches
# DataTable's double-click tolerance.
const _DRAG_DEAD_ZONE := 5.0 # pixels


static func matches(column: PropertyColumn) -> bool:
	return column.type in [TYPE_FLOAT, TYPE_INT] and column.property_hint == PROPERTY_HINT_RANGE


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
) -> void:
	var table := column.get_table()
	var font := table.font
	var font_size := table.font_size
	var cell_value := to_displayed_number(value, column)
	var range_cfg := get_range_config(column)
	var progress: float = inverse_lerp(range_cfg.get(&"min"), range_cfg.get(&"max"), cell_value)
	var progress_color := _get_interpolated_three_colors(
		table.get_theme_color(&"axis_x_color", &"Editor"),
		table.get_theme_color(&"executing_line_color", &"CodeEdit"),
		table.get_theme_color(&"success_color", &"Editor"),
		progress,
	)
	if column.read_only:
		progress_color = table.font_readonly_color

	var scale := EditorInterface.get_editor_scale()
	var bar := rect.grow(-2.0 * scale)
	var fill := Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y))

	var suffix := get_suffix(column)
	var display_text := _get_display_text(
		format_number(cell_value, column) + (SUFFIX_SEPARATOR + suffix if suffix else ""),
		font,
		font_size,
		rect.size.x,
	)
	var text_width := font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var text_pos := Vector2(
		rect.position.x + (rect.size.x - text_width) / 2.0,
		get_text_baseline_y(font, font_size, rect.position.y, rect.size.y),
	)
	var covered_text := ""
	if fill.size.x > 0.0:
		covered_text = _get_covered_text(display_text, font, font_size, fill.end.x - text_pos.x)

	canvas.draw_rect(bar, table.get_theme_color(&"background", &"Editor"))
	canvas.draw_string(
		font,
		text_pos,
		display_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		resolve_text_color(column, table.font_color),
	)
	canvas.draw_rect(fill, progress_color)
	if not covered_text.is_empty():
		@warning_ignore("integer_division")
		canvas.draw_string_outline(
			font,
			text_pos,
			covered_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			font_size / 3,
			progress_color,
		)
		canvas.draw_string(
			font,
			text_pos,
			covered_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color.BLACK,
		)
	var border_color := table.get_theme_color(&"extra_border_color_2", &"Editor")
	canvas.draw_rect(bar, border_color, false, 1.0 * scale)


static func suppresses_tooltip() -> bool:
	return true


static func get_sort_key(value: Variant, _column: PropertyColumn) -> Variant:
	return float(value)


static func handle_input(
	event: InputEvent,
	rect: Rect2,
	_value: Variant,
	column: PropertyColumn,
	state: Dictionary,
) -> Dictionary:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# claim the drag; value doesn't move until motion leaves the dead zone
			return { &"commit": false, &"state": { &"press_position": event.position } }
		return { &"commit": true } # motion already applied the value

	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var is_dragging: bool = state.get(&"is_dragging", false)
		var press_position: Vector2 = state.get(&"press_position", event.position)
		if not is_dragging and event.position.distance_to(press_position) < _DRAG_DEAD_ZONE:
			return { }
		var new_value: Variant = _compute_drag_value(
			event.position,
			column,
			rect.position.x,
			rect.size.x,
		)
		if new_value == null:
			return { }
		return { &"value": new_value, &"commit": false, &"state": { &"is_dragging": true } }

	return { }


static func _get_covered_text(text: String, font: Font, size: int, covered_width: float) -> String:
	var count := 0
	while count < text.length():
		var string_size := font.get_string_size(
			text.left(count),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			size,
		)
		var char_start := string_size.x
		if char_start >= covered_width:
			break
		count += 1
	return text.left(count)


static func _get_display_text(text: String, font: Font, font_size: int, max_width: float) -> String:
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
	var clamped_t := clampf(progress, 0.0, 1.0)
	if clamped_t <= 0.5:
		return start_color.lerp(mid_color, clamped_t * 2.0)
	else:
		return mid_color.lerp(end_color, (clamped_t - 0.5) * 2.0)


static func _compute_drag_value(
	mouse_pos: Vector2,
	column: PropertyColumn,
	cell_x: float,
	cell_width: float,
) -> Variant:
	var margin := 4.0
	var bar_x := cell_x + margin
	var bar_w := cell_width - margin * 2.0
	if bar_w <= 0:
		return null

	var range_cfg := get_range_config(column)
	var weight := (mouse_pos.x - bar_x) / bar_w
	var number := snap_number(lerpf(range_cfg.get(&"min"), range_cfg.get(&"max"), weight), column)
	return from_displayed_number(number, column)
