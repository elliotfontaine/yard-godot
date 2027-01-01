# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
## A column of the registry table, which shows a property of the entries. Its subclasses draw,
## edit, sort and filter the cells of each kind of property, and PropertyColumnFactory picks one
## for a property. By itself, it shows the value as text, which can't be edited.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const ClassUtils := Namespace.ClassUtils

const TEXT_TYPES: Array[Variant.Type] = [TYPE_STRING, TYPE_STRING_NAME]

static var _baseline_offsets: Dictionary[Array, float] = { }

var type: Variant.Type
var property_hint: PropertyHint
var hint_string: String
var class_string: String
var custom_font_color: Color
var custom_font: Font
## Whether the cells can't have the value of another one, as for IDs.
var has_unique_values := false

var _cache: Dictionary = { }


func _init(
	p_id: StringName = &"",
	p_title: String = "",
	p_type: Variant.Type = TYPE_NIL,
	p_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
) -> void:
	super(p_id, p_title)
	type = p_type
	alignment = p_alignment
	if p_type in [TYPE_INT, TYPE_FLOAT]:
		alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var text := str(value) if value != null else ""
	draw_text(rect, text, resolve_text_color(), resolve_font())


func _get_sort_key(value: Variant) -> Variant:
	return str(value)


func _get_filter_text(value: Variant) -> String:
	return str(value)


func _get_tooltip(_row: StringName, value: Variant) -> String:
	return var_to_str(value)


func _can_hold(value: Variant) -> bool:
	if has_unique_values:
		return false
	if type in TEXT_TYPES:
		return typeof(value) in TEXT_TYPES
	var compute_types := ClassUtils.get_declared_types.bind(type, property_hint, hint_string)
	return ClassUtils.is_assignable(value, get_cached(&"declared_types", compute_types))


func _get_copied_text(value: Variant) -> String:
	return str(value) if type in TEXT_TYPES else var_to_str(value)


## Also reads the text typed in the editors of [method _create_line_edit].
func _parse_text(text: String) -> Variant:
	if type in TEXT_TYPES:
		return type_convert(text, type)
	# str_to_var() would create the objects that the text describes, and run their scripts.
	if RegEx.create_from_string("\\bObject\\b").search(text):
		return null
	var value: Variant = str_to_var(text)
	return value if _can_hold(value) else null


## Covers the cell with a control editor, and selects the text of a LineEdit.
func _open_editor(editor: Node, rect: Rect2) -> void:
	super(editor, rect)
	var line_edit := editor as LineEdit
	if line_edit:
		line_edit.select_all()


func _update_cache() -> void:
	_cache.clear()


## Virtual method which can be overridden to return [code]true[/code] if the cells open an editor
## of their own when activated, rather than only reacting to their input.
func has_editor() -> bool:
	return false


## Generic memoization for the columns to cache their own derived data (parsed hint strings, etc.).
func get_cached(key: StringName, compute: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = compute.call()
	return _cache[key]


## The custom font of the column, else [param fallback_font]. Null means the font of the table.
func resolve_font(fallback_font: Font = null) -> Font:
	return custom_font if custom_font else fallback_font


## The color of the text of a cell: the read-only color of the table if the column is read-only,
## else [param override], else the custom color of the column. Transparent otherwise, for the color
## that DataTableColumn.draw_text() picks.
func resolve_text_color(override := Color.TRANSPARENT) -> Color:
	if read_only:
		return get_table().get_font_readonly_color()
	if override.a > 0.0:
		return override
	if custom_font_color:
		return custom_font_color
	return Color.TRANSPARENT


## Translates through the editor's domain, where plugin.gd adds YARD's own translations.
static func editor_tr(message: StringName) -> String:
	return TranslationServer.get_or_add_domain(&"godot.editor").translate(message)


## The baseline that centers text vertically in a rect, the same whatever the text.
static func get_text_baseline_y(
	font: Font,
	font_size: int,
	cell_y: float,
	cell_height: float,
) -> float:
	var key := [font.get_instance_id(), font_size]
	if not _baseline_offsets.has(key):
		var reference_line := TextLine.new()
		reference_line.add_string("x", font, font_size)
		var ascent := reference_line.get_line_ascent()
		var descent := reference_line.get_line_descent()
		_baseline_offsets[key] = ascent - descent
	return cell_y + (cell_height + _baseline_offsets[key]) / 2.0


## Returns a LineEdit that edits a cell as text, starting with [param text], which stands for
## [param value]. Submitting the text, or leaving the field after changing it, commits what
## [method _parse_text] makes of it, or cancels the edit if that is [code]null[/code].
## Submitting the same text commits [param value], which the text may round. Escape cancels the edit.
func _create_line_edit(text: String, value: Variant) -> LineEdit:
	var line_edit := LineEdit.new()
	line_edit.text = text
	line_edit.alignment = alignment
	line_edit.text_submitted.connect(
		func(submitted_text: String) -> void:
			if submitted_text == text:
				commit_edit(value)
			else:
				_commit_editor_text(submitted_text)
	)
	line_edit.focus_exited.connect(
		func() -> void:
			if line_edit.text == text:
				cancel_edit()
			else:
				_commit_editor_text(line_edit.text)
	)
	_setup_cancel_on_escape(line_edit)
	return line_edit


func _setup_cancel_on_escape(field: Control) -> void:
	field.gui_input.connect(
		func(event: InputEvent) -> void:
			if event.is_action_pressed(&"ui_cancel"):
				field.accept_event()
				cancel_edit()
	)


## Whether [param editor] is still the editor of an edit, for the callbacks that can run once its
## edit has ended.
static func _is_editor_in_use(editor: Node) -> bool:
	return is_instance_valid(editor) and not editor.is_queued_for_deletion()


# Godot misses the mouse release when a dialog closes on the press, as its window no longer exists.
# The editor then refuses to undo, as if the button were still held.
# See https://github.com/godotengine/godot/issues/115341.
static func _send_missed_mouse_release() -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	var tree := Engine.get_main_loop() as SceneTree
	while DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT:
		await tree.process_frame
	await tree.process_frame # The actual release, if there is one, comes first.
	if (
		not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		or DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT
	):
		return
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = tree.root.get_mouse_position()
	release.global_position = release.position
	Input.parse_input_event(release)


func _commit_editor_text(text: String) -> void:
	var value: Variant = _parse_text(text)
	if value == null:
		cancel_edit()
	else:
		commit_edit(value)
