# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends ItemList
## The list of opened registries, with their number of entries at the right.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const EditorThemeUtils := Namespace.EditorThemeUtils

## Number of entries of the registries, by UID: the metadata of their item.
var entry_counts: Dictionary[String, int] = { }:
	set(new):
		entry_counts = new
		_update_text_width()
		queue_redraw()


func _ready() -> void:
	if EditorThemeUtils.is_in_edited_scene(self):
		return

	text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	resized.connect(_update_text_width)
	theme_changed.connect(_update_text_width)
	get_v_scroll_bar().visibility_changed.connect(_update_text_width)


# An ItemList has no columns: the numbers are drawn over it.
func _draw() -> void:
	var color := get_theme_color(&"font_disabled_color", &"Editor")
	for index: int in item_count:
		var line := _get_count_line(index)
		var rect := get_item_rect(index)
		var line_position := Vector2(
			_get_right_edge() - line.get_size().x,
			rect.position.y - get_v_scroll_bar().value + (rect.size.y - line.get_size().y) / 2.0,
		)
		line.draw(get_canvas_item(), line_position.floor(), color)


# Leaves room for the numbers: a name too long is trimmed before them.
func _update_text_width() -> void:
	var count_width := 0.0
	for index: int in item_count:
		count_width = maxf(count_width, _get_count_line(index).get_size().x)
	var margin := get_theme_stylebox(&"panel").get_margin(SIDE_LEFT) \
			+ 8 * EditorInterface.get_editor_scale()
	fixed_column_width = maxi(1, floori(_get_right_edge() - count_width - margin))


func _get_right_edge() -> float:
	var scroll_bar := get_v_scroll_bar()
	var scroll_bar_width := scroll_bar.size.x if scroll_bar.visible else 0.0
	return size.x - scroll_bar_width - get_theme_stylebox(&"panel").get_margin(SIDE_RIGHT) \
			- 4 * EditorInterface.get_editor_scale()


func _get_count_line(index: int) -> TextLine:
	var line := TextLine.new()
	var count: int = entry_counts.get(get_item_metadata(index), 0)
	line.add_string(str(count), get_theme_font(&"font"), get_theme_font_size(&"font_size"))
	return line
