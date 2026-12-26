# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/math_cell_type.gd"
## Vector2/3/4, Vector2i/3i/4i, Rect2, Rect2i, Quaternion, Plane and AABB columns: the math
## types whose components are numbers. Components are drawn and edited side by side, one
## LineEdit each.

## The value being edited, whose components read_editor_value() replaces.
const VALUE_META := &"value"


static func matches(column: PropertyColumn) -> bool:
	return COMPONENT_AXES.has(column.type) and column.type not in MATRIX_TYPES


## A few numbers read well as code, as in the other cells.
static func get_tooltip(value: Variant, _column: PropertyColumn) -> String:
	return var_to_str(value)


static func has_editor() -> bool:
	return true


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
	on_finished: Callable,
) -> Node:
	var edited_value: Variant = type_convert(value, column.type)
	var editor := HBoxContainer.new()
	editor.set_meta(VALUE_META, edited_value)
	editor.add_theme_constant_override(&"separation", 0)
	owner.add_child(editor)
	editor.position = rect.position
	editor.size = rect.size

	# Moving between the component fields keeps the editor open. Leaving all of them commits.
	var viewport := owner.get_viewport()
	var finish_if_focus_left := func(new_focus: Control) -> void:
		if not editor.is_queued_for_deletion() and not editor.is_ancestor_of(new_focus):
			on_finished.call(true)
	viewport.gui_focus_changed.connect(finish_if_focus_left)
	editor.tree_exiting.connect(
		func() -> void:
			viewport.gui_focus_changed.disconnect(finish_if_focus_left),
	)

	var components := get_components(edited_value, column)
	var labels := get_labels(column)
	var table := column.get_table()
	var margin := table.cell_margin if table else 0
	for i: int in components.size():
		var line_edit := LineEdit.new()
		editor.add_child(line_edit)
		_add_label(line_edit, labels[i], _get_label_color(line_edit, column, i), margin)
		line_edit.text = format_number(components[i], column)
		line_edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_edit.add_theme_constant_override(&"minimum_character_width", 2)
		line_edit.text_submitted.connect(
			func(_text: String) -> void:
				on_finished.call(true),
		)
		line_edit.gui_input.connect(
			func(event: InputEvent) -> void:
				if event.is_action_pressed(&"ui_cancel"):
					on_finished.call(true),
		)
		line_edit.select_all_on_focus = true

	var focused_field: LineEdit = editor.get_child(
		_get_clicked_index(owner, rect, components.size()),
	)
	focused_field.grab_focus()
	focused_field.select_all()
	return editor


## Components whose text doesn't parse keep their previous value.
static func read_editor_value(editor: Node, column: PropertyColumn) -> Variant:
	var components := get_components(editor.get_meta(VALUE_META), column)
	for i: int in editor.get_child_count():
		var text := (editor.get_child(i) as LineEdit).text.strip_edges()
		if text.is_valid_float():
			components[i] = snap_number(text.to_float(), column)
	return make_value(column.type, components)


## The value made of these components: the reverse of get_components().
static func make_value(type: Variant.Type, components: Array) -> Variant:
	match type:
		TYPE_RECT2:
			return Rect2(components[0], components[1], components[2], components[3])
		TYPE_RECT2I:
			return Rect2i(components[0], components[1], components[2], components[3])
		TYPE_PLANE:
			return Plane(components[0], components[1], components[2], components[3])
		TYPE_AABB:
			return AABB(
				Vector3(components[0], components[1], components[2]),
				Vector3(components[3], components[4], components[5]),
			)
	# Vectors and quaternions index their components.
	var value: Variant = type_convert(null, type)
	for i: int in components.size():
		value[i] = components[i]
	return value


## Draws the label inside the field, where draw_cell puts it, and starts the text right
## after it, so editing doesn't move the label or the value.
static func _add_label(line_edit: LineEdit, label: String, color: Color, margin: int) -> void:
	var font := line_edit.get_theme_font(&"font")
	var font_size := line_edit.get_theme_font_size(&"font_size")
	var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var style := line_edit.get_theme_stylebox(&"normal").duplicate() as StyleBox
	style.content_margin_left = margin + label_width + margin
	line_edit.add_theme_stylebox_override(&"normal", style)
	line_edit.draw.connect(
		func() -> void:
			var baseline_y := get_text_baseline_y(font, font_size, 0.0, line_edit.size.y)
			line_edit.draw_string(
				font,
				Vector2(margin, baseline_y),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				font_size,
				color,
			),
	)


## The component under the mouse when a double-click started the edit (DataTable
## starts it on the press), else the first one, as when Enter started it.
static func _get_clicked_index(owner: Control, rect: Rect2, count: int) -> int:
	var mouse := owner.get_local_mouse_position()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not rect.has_point(mouse):
		return 0
	return clampi(floori((mouse.x - rect.position.x) / (rect.size.x / count)), 0, count - 1)
