# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd"
## Color columns, edited with the inspector's own color picker: it keeps the picker mode,
## shape, presets and palettes chosen in the inspector, and hides the alpha channel of
## `@export_color_no_alpha` columns. As in the inspector, the cell shows the color being
## picked, clicking away from the picker commits it and Escape cancels it.


static func matches(column: ColumnConfig) -> bool:
	return column.type == TYPE_COLOR


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value is not Color:
		draw_text(
			canvas,
			rect,
			str(value) if value != null else "",
			resolve_font(column, style.font),
			style.font_size,
			column.h_alignment,
			resolve_text_color(column, style),
		)
		return

	var color: Color = value
	var inner := rect.grow(-2.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return

	var border_alpha := 0.65 if color.a < 0.25 else 0.35

	if color.a < 1.0:
		var tile := 6.0
		var x0 := inner.position.x
		var y0 := inner.position.y
		var x1 := inner.end.x
		var y1 := inner.end.y
		var y := y0
		var row_i := 0
		while y < y1:
			var x := x0
			var col_i := 0
			while x < x1:
				var bg := (
					Color(0, 0, 0, 0.10)
					if ((row_i + col_i) % 2) == 0
					else Color(1, 1, 1, 0.10)
				)
				canvas.draw_rect(
					Rect2(Vector2(x, y), Vector2(min(tile, x1 - x), min(tile, y1 - y))),
					bg,
					true,
				)
				x += tile
				col_i += 1
			y += tile
			row_i += 1

	canvas.draw_rect(inner, color, true)
	canvas.draw_rect(inner, Color(1, 1, 1, border_alpha), false, 1.0)


static func has_editor() -> bool:
	return true


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	var c := Color(value)
	return [c.h, c.s, c.v, c.a]


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	var editor := EditedColor.new()
	editor.color = value
	owner.add_child(editor)

	var property := EditorInspector.instantiate_property_editor(
		editor,
		TYPE_COLOR,
		"color",
		column.property_hint,
		column.hint_string,
		PROPERTY_USAGE_DEFAULT,
	)
	property.set_object_and_property(editor, &"color")
	property.hide() # Only its popup shows.
	editor.add_child(property)
	property.update_property()

	editor.button = property.find_children("*", "ColorPickerButton", true, false)[0]
	editor.button.popup_closed.connect(
		func() -> void:
			if not is_instance_valid(editor) or editor.is_queued_for_deletion():
				return # The edit already ended some other way.
			# Escape puts the original color back: nothing to save then.
			on_finished.call(not editor.button.color.is_equal_approx(value)),
	)

	# Placed as ColorPickerButton.pressed() places it, with the cell as the button: centered
	# below the cell, or above it if there is no room below and the cell is in the bottom half.
	var popup := editor.button.get_popup()
	popup.reset_size()
	var popup_size := popup.get_contents_minimum_size()
	var cell_y := owner.global_position.y + rect.position.y
	var viewport_height := owner.get_viewport_rect().size.y
	var show_above := (
		cell_y + rect.size.y + popup_size.y > viewport_height
		and cell_y * 2 + rect.size.y > viewport_height
	)
	var offset := Vector2(
		(rect.size.x - popup_size.x) / 2,
		-popup_size.y if show_above else rect.size.y,
	)
	popup.position = Vector2i(owner.get_screen_position() + rect.position + offset)
	popup.popup()
	return editor


static func read_editor_value(editor: Node, _column: ColumnConfig) -> Variant:
	var edited_color: EditedColor = editor
	return edited_color.button.color


## The cell shows the color being picked, as the inspector does.
static func get_preview_signal(editor: Node) -> Signal:
	var edited_color: EditedColor = editor
	return edited_color.button.color_changed


static func get_tooltip(value: Variant, column: ColumnConfig) -> String:
	if value is Color:
		if column.property_hint == PROPERTY_HINT_COLOR_NO_ALPHA:
			return "R: %.2f\nG: %.2f\nB: %.2f\n" % [value.r, value.g, value.b]
		return "R: %.2f\nG: %.2f\nB: %.2f\nA: %.2f\n" % [value.r, value.g, value.b, value.a]
	return super(value, column)


## The object the inspector's color editor edits, and the editor Node DataTable keeps. The
## color editor is its child, so the two are freed together.
class EditedColor extends Node:
	var color: Color
	var button: ColorPickerButton
