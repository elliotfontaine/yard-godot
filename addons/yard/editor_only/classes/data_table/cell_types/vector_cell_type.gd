# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/math_cell_type.gd"
## Vector2/3/4 and Vector2i/3i/4i columns. Components are drawn and edited side
## by side, one LineEdit each.


static func matches(column: ColumnConfig) -> bool:
	return COMPONENT_COUNTS.has(column.type)


static func has_editor() -> bool:
	return true


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	var vector: Variant = type_convert(value, column.type)
	var editor := HBoxContainer.new()
	editor.set_meta(&"vector", vector)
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

	var count := _get_count(column)
	for i: int in count:
		var line_edit := LineEdit.new()
		editor.add_child(line_edit)
		_add_axis_label(line_edit, AXES[i])
		line_edit.text = format_number(vector[i], column)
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

	var focused_field: LineEdit = editor.get_child(_get_clicked_index(owner, rect, count))
	focused_field.grab_focus()
	focused_field.select_all()
	return editor


## Components whose text doesn't parse keep their previous value.
static func read_editor_value(editor: Node, column: ColumnConfig) -> Variant:
	var vector: Variant = editor.get_meta(&"vector")
	for i: int in editor.get_child_count():
		var text := (editor.get_child(i) as LineEdit).text.strip_edges()
		if not text.is_valid_float():
			continue
		vector[i] = snap_number(text.to_float(), column)
	return vector


## Draws the axis label inside the field, where draw_cell puts it, and starts the
## text right after it, so editing doesn't move the label or the value.
static func _add_axis_label(line_edit: LineEdit, axis: String) -> void:
	var font := line_edit.get_theme_font(&"font")
	var font_size := line_edit.get_theme_font_size(&"font_size")
	var axis_color := _get_axis_color(line_edit, axis)
	var x_margin: int = H_ALIGNMENT_MARGINS[HORIZONTAL_ALIGNMENT_LEFT]
	var style := line_edit.get_theme_stylebox(&"normal").duplicate() as StyleBox
	style.content_margin_left = _get_axis_label_width(axis, font, font_size) + x_margin
	line_edit.add_theme_stylebox_override(&"normal", style)
	line_edit.draw.connect(
		func() -> void:
			draw_text(
				line_edit,
				Rect2(Vector2.ZERO, line_edit.size),
				axis,
				font,
				font_size,
				HORIZONTAL_ALIGNMENT_LEFT,
				axis_color,
			),
	)


## The component under the mouse when a double-click started the edit (DataTable
## starts it on the press), else the first one, as when Enter started it.
static func _get_clicked_index(owner: Control, rect: Rect2, count: int) -> int:
	var mouse := owner.get_local_mouse_position()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not rect.has_point(mouse):
		return 0
	return clampi(floori((mouse.x - rect.position.x) / (rect.size.x / count)), 0, count - 1)
