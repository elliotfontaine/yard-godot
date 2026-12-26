# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/data_table/data_table_column.gd"
## A column of the registry table, which shows a property of the entries. Its subclasses draw,
## edit, sort and filter the cells of each kind of property, and PropertyColumnFactory picks one
## for a property. Until they are all ported, the others forward to the [member cell_type] of the
## column.

const CellType := Namespace.CellType

var type: Variant.Type
var property_hint: PropertyHint
var hint_string: String
var class_string: String
var custom_font_color: Color
var custom_font: Font
## The script, which extends CellType, that draws, edits, sorts and filters the cells. Picked by
## PropertyColumnFactory.create_column() from the type and the export hint of the property.
var cell_type: GDScript = CellType

var _cache: Dictionary = { }
var _input_state: Dictionary = { } # Kept for the cell type between the events of an input.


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


func _draw_cell(canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	cell_type.draw_cell(canvas, rect, value, self)


func _get_sort_key(value: Variant) -> Variant:
	return cell_type.get_sort_key(value, self)


func _get_filter_text(value: Variant) -> String:
	return str(cell_type.get_filter_key(value, self))


func _get_tooltip(_row: StringName, value: Variant) -> String:
	return "" if cell_type.suppresses_tooltip() else cell_type.get_tooltip(value, self)


func _cell_input(event: InputEvent, rect: Rect2, _row: StringName, value: Variant) -> bool:
	var mouse_button := event as InputEventMouseButton
	if mouse_button and mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT:
		_input_state = { }
	var result: Dictionary = cell_type.handle_input(event, rect, value, self, _input_state)
	if result.is_empty():
		return false
	_input_state = result.get(&"state", _input_state)
	if result.get(&"commit", false):
		commit_edit(result.get(&"value", value))
	elif result.has(&"value"):
		preview_edit(result[&"value"])
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	if not cell_type.has_editor():
		return null
	# The editor of the cell type places itself in the table: this control only holds it.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_meta(&"value", value)
	holder.set_meta(&"cell_type", cell_type)
	return holder


func _open_editor(editor: Node, rect: Rect2) -> void:
	if not editor.has_meta(&"cell_type"):
		super(editor, rect)
		var line_edit := editor as LineEdit
		if line_edit:
			line_edit.select_all()
		return
	var editor_cell_type: GDScript = editor.get_meta(&"cell_type")
	var holder: Control = editor
	var on_finished := func(save_changes: bool) -> void:
		if not is_instance_valid(holder) or holder.is_queued_for_deletion():
			return
		if save_changes:
			var editor_node: Node = holder.get_meta(&"cell_editor")
			commit_edit(type_convert(editor_cell_type.read_editor_value(editor_node, self), type))
		else:
			cancel_edit()
	var cell_editor: Node = editor_cell_type.create_editor(
		holder,
		rect,
		holder.get_meta(&"value"),
		self,
		on_finished,
	)
	holder.set_meta(&"cell_editor", cell_editor)
	var preview_signal: Signal = editor_cell_type.get_preview_signal(cell_editor)
	if not preview_signal.is_null():
		preview_signal.connect(
			func(value: Variant) -> void:
				if is_instance_valid(holder) and not holder.is_queued_for_deletion():
					preview_edit(value)
		)


func _update_cache() -> void:
	_cache.clear()


## Whether the cells open an editor of their own when activated, rather than only reacting to their
## input.
func has_editor() -> bool:
	return cell_type.has_editor()


## Virtual method which can be overridden to return the value that [param text], typed in an
## editor, stands for, or [code]null[/code] if it stands for none. By default, converts it to the
## type of the column.
func parse_editor_text(text: String) -> Variant:
	return type_convert(text, type)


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
		return get_table().font_readonly_color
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
	var reference_line := TextLine.new()
	reference_line.add_string("x", font, font_size)
	var ascent := reference_line.get_line_ascent()
	var descent := reference_line.get_line_descent()
	return cell_y + (cell_height + ascent - descent) / 2.0


## Returns a LineEdit that edits a cell as text, starting with [param text]. Submitting the text,
## or leaving the field, commits what [method parse_editor_text] makes of it, or cancels the edit
## if that is [code]null[/code].
func _create_line_edit(text: String) -> LineEdit:
	var line_edit := LineEdit.new()
	line_edit.text = text
	line_edit.alignment = alignment
	line_edit.text_submitted.connect(_commit_editor_text.bind(line_edit).unbind(1))
	line_edit.focus_exited.connect(_commit_editor_text.bind(line_edit))
	line_edit.editing_toggled.connect(
		func(toggled_on: bool) -> void:
			if not toggled_on:
				_commit_editor_text(line_edit)
	)
	return line_edit


## Whether [param editor] is still the editor of an edit, for the callbacks that can run once its
## edit has ended.
static func _is_editor_in_use(editor: Node) -> bool:
	return is_instance_valid(editor) and not editor.is_queued_for_deletion()


func _commit_editor_text(line_edit: LineEdit) -> void:
	var value: Variant = parse_editor_text(line_edit.text)
	if value == null:
		cancel_edit()
	else:
		commit_edit(value)
