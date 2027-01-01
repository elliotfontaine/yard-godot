# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Color columns, edited with the inspector's own color picker: it keeps the picker mode,
## shape, presets and palettes chosen in the inspector, and hides the alpha channel of
## `@export_color_no_alpha` columns. As in the inspector, the cell shows the color being
## picked, clicking away from the picker commits it and Escape cancels it.

const PropertyColumn := Namespace.PropertyColumn


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_COLOR


func _draw_cell(canvas: CanvasItem, rect: Rect2, row: StringName, value: Variant) -> void:
	if value is not Color:
		super(canvas, rect, row, value)
		return

	var color: Color = value
	var inner := rect.grow(-2.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return

	var border_alpha := 0.65 if color.a < 0.25 else 0.35

	if color.a < 1.0:
		var tile := 6.0
		var y := inner.position.y
		var row_idx := 0
		while y < inner.end.y:
			var x := inner.position.x
			var column_idx := 0
			while x < inner.end.x:
				var tile_color := (
					Color(0, 0, 0, 0.10)
					if ((row_idx + column_idx) % 2) == 0
					else Color(1, 1, 1, 0.10)
				)
				var tile_size := Vector2(minf(tile, inner.end.x - x), minf(tile, inner.end.y - y))
				canvas.draw_rect(Rect2(Vector2(x, y), tile_size), tile_color, true)
				x += tile
				column_idx += 1
			y += tile
			row_idx += 1

	canvas.draw_rect(inner, color, true)
	canvas.draw_rect(inner, Color(1, 1, 1, border_alpha), false, 1.0)


func _get_sort_key(value: Variant) -> Variant:
	var color := Color(value)
	return [color.h, color.s, color.v, color.a]


func _get_tooltip(row: StringName, value: Variant) -> String:
	if value is Color:
		if property_hint == PROPERTY_HINT_COLOR_NO_ALPHA:
			return "R: %.2f\nG: %.2f\nB: %.2f\n" % [value.r, value.g, value.b]
		return "R: %.2f\nG: %.2f\nB: %.2f\nA: %.2f\n" % [value.r, value.g, value.b, value.a]
	return super(row, value)


func _can_hold(value: Variant) -> bool:
	return value is Color and (value.a == 1.0 or property_hint != PROPERTY_HINT_COLOR_NO_ALPHA)


func _get_copied_text(value: Variant) -> String:
	return "#" + value.to_html()


func _parse_text(text: String) -> Variant:
	if not Color.html_is_valid(text):
		return null
	var color := Color.html(text)
	return Color(color, 1.0) if property_hint == PROPERTY_HINT_COLOR_NO_ALPHA else color


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var editor := EditedColor.new()
	editor.color = type_convert(value, TYPE_COLOR)
	return editor


## Builds the inspector's color editor, and pops up its picker over the table. Placed as
## ColorPickerButton.pressed() places it, with the cell as the button: centered below the cell,
## or above it if there is no room below and the cell is in the bottom half.
func _open_editor(editor: Node, rect: Rect2) -> void:
	var edited_color: EditedColor = editor
	var initial_color := edited_color.color
	var property := EditorInspector.instantiate_property_editor(
		edited_color,
		TYPE_COLOR,
		"color",
		property_hint,
		hint_string,
		PROPERTY_USAGE_DEFAULT,
	)
	property.set_object_and_property(edited_color, &"color")
	property.hide() # Only its popup shows.
	edited_color.add_child(property)
	property.update_property()

	var button: ColorPickerButton = property.find_children("*", "ColorPickerButton", true, false)[0]
	edited_color.button = button
	button.color_changed.connect(
		func(color: Color) -> void:
			if _is_editor_in_use(edited_color):
				preview_edit(color)
	)
	button.popup_closed.connect(
		func() -> void:
			if not _is_editor_in_use(edited_color):
				return # The edit already ended some other way.
			# Escape puts the original color back: nothing to save then.
			if button.color.is_equal_approx(initial_color):
				cancel_edit()
			else:
				commit_edit(button.color)
	)

	var table := get_table()
	var popup := button.get_popup()
	popup.reset_size()
	var popup_size := popup.get_contents_minimum_size()
	var cell_y := table.global_position.y + rect.position.y
	var viewport_height := table.get_viewport_rect().size.y
	var show_above := (
		cell_y + rect.size.y + popup_size.y > viewport_height
		and cell_y * 2 + rect.size.y > viewport_height
	)
	var offset := Vector2(
		(rect.size.x - popup_size.x) / 2,
		-popup_size.y if show_above else rect.size.y,
	)
	popup.position = Vector2i(table.get_screen_position() + rect.position + offset)
	popup.popup()
	_focus_hex_field.call_deferred(button.get_picker())


# As ColorPickerButton.pressed() does, so that a color can be pasted without a click. Selected here
# too: the double click that opens the editor may still hold the mouse button, and LineEdit then
# waits for its release to select its text.
static func _focus_hex_field(picker: ColorPicker) -> void:
	if not picker.is_hex_visible():
		return
	for line_edit: LineEdit in picker.find_children("*", "LineEdit", true, false):
		# The other fields are those of the sliders, and those of menus that are hidden.
		if line_edit.is_visible_in_tree() and not (line_edit.get_parent() is SpinBox):
			line_edit.grab_focus()
			line_edit.select_all()
			return


## The object the inspector's color editor edits, and the editor Node the table keeps. The
## color editor is its child, so the two are freed together.
class EditedColor extends Node:
	var color: Color
	var button: ColorPickerButton
