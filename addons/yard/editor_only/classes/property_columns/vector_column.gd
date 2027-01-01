# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/math_column.gd"
## Vector2/3/4, Vector2i/3i/4i, Rect2, Rect2i, Quaternion, Plane and AABB columns: the math
## types whose components are numbers. Components are drawn and edited side by side, one
## LineEdit each.

## The value being edited, whose components read_editor_value() replaces.
const VALUE_META := &"value"


static func matches(column: PropertyColumn) -> bool:
	return COMPONENT_AXES.has(column.type) and column.type not in MATRIX_TYPES


## A few numbers read well as code, as in the other cells.
func _get_tooltip(_row: StringName, value: Variant) -> String:
	return var_to_str(value)


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var edited_value: Variant = type_convert(value, type)
	var editor := HBoxContainer.new()
	editor.set_meta(VALUE_META, edited_value)
	editor.add_theme_constant_override(&"separation", 0)
	for component: Variant in get_components(edited_value):
		var line_edit := LineEdit.new()
		editor.add_child(line_edit)
		line_edit.text = format_number(component)
		line_edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_edit.add_theme_constant_override(&"minimum_character_width", 2)
		line_edit.select_all_on_focus = true
		line_edit.text_submitted.connect(_commit_fields.bind(editor).unbind(1))
		_setup_cancel_on_escape(line_edit)
	return editor


## Places the fields over the cell, each with its label, and focuses the one under the mouse.
## Moving between the fields keeps the edit going: leaving all of them commits it if a number
## has changed.
func _open_editor(editor: Node, rect: Rect2) -> void:
	var box: HBoxContainer = editor
	box.position = rect.position
	box.size = rect.size
	var labels := get_labels()
	var margin := get_table().get_cell_margin()
	for i: int in box.get_child_count():
		var line_edit: LineEdit = box.get_child(i)
		_add_label(line_edit, labels[i], _get_label_color(line_edit, i), margin)

	var viewport := box.get_viewport()
	var initial_value: Variant = read_editor_value(box)
	var end_edit_if_focus_left := func(new_focus: Control) -> void:
		if box.is_queued_for_deletion() or box.is_ancestor_of(new_focus):
			return
		if read_editor_value(box) == initial_value:
			cancel_edit()
		else:
			_commit_fields(box)
	viewport.gui_focus_changed.connect(end_edit_if_focus_left)
	box.tree_exiting.connect(
		func() -> void:
			viewport.gui_focus_changed.disconnect(end_edit_if_focus_left)
	)

	var focused_field: LineEdit = box.get_child(_get_clicked_index(rect, box.get_child_count()))
	focused_field.grab_focus()
	focused_field.select_all()


## The value that the fields of [param editor] make. Components whose text hasn't changed, which may
## round them, or doesn't parse keep their previous value.
func read_editor_value(editor: HBoxContainer) -> Variant:
	var components := get_components(editor.get_meta(VALUE_META))
	for i: int in editor.get_child_count():
		var text := (editor.get_child(i) as LineEdit).text.strip_edges()
		if text.is_valid_float() and text != format_number(components[i]):
			components[i] = snap_number(text.to_float())
	return make_value(type, components)


## The value of [param value_type] made of these components: the reverse of get_components().
static func make_value(value_type: Variant.Type, components: Array) -> Variant:
	match value_type:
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
	var value: Variant = type_convert(null, value_type)
	for i: int in components.size():
		value[i] = components[i]
	return value


func _commit_fields(editor: HBoxContainer) -> void:
	commit_edit(read_editor_value(editor))


## The component under the mouse when a double-click started the edit (the table starts it on
## the press), else the first one, as when Enter started it.
func _get_clicked_index(rect: Rect2, count: int) -> int:
	var mouse := get_table().get_local_mouse_position()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not rect.has_point(mouse):
		return 0
	return clampi(floori((mouse.x - rect.position.x) / (rect.size.x / count)), 0, count - 1)


## Draws the label inside the field, where _draw_cell() puts it, and starts the text right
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
