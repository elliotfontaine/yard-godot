# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/thumbnail_cell_type.gd"
## Resource columns: a thumbnail + label (see get_label()), edited through the
## editor's Quick Open dialog. Picking a file commits; closing the dialog cancels.

const ClassUtils := Namespace.ClassUtils
const YardSettings := Namespace.YardSettings


static func matches(column: ColumnConfig) -> bool:
	return column.type == TYPE_OBJECT and column.property_hint == PROPERTY_HINT_RESOURCE_TYPE


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value is not Resource:
		draw_text(
			canvas,
			rect,
			editor_tr("<empty>"),
			resolve_font(column, style.font),
			style.font_size,
			column.h_alignment,
			style.readonly_font_color, # Gray, so an empty slot doesn't read like typed-in text.
		)
		return

	var res: Resource = value
	var texture: Texture2D = (
		res
		if res is Texture2D
		else style.get_thumbnail.call(res.resource_path, ClassUtils.get_type_name(res))
	)
	draw_thumbnail_and_text(
		canvas,
		rect,
		texture,
		get_label(res),
		resolve_font(column, style.font),
		resolve_text_color(column, style),
		column,
		style,
	)


static func has_editor() -> bool:
	return true


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	if value is Resource:
		return get_label(value)
	return str(value)


static func get_filter_key(value: Variant, _column: ColumnConfig) -> Variant:
	if value is Resource:
		return get_label(value)
	return editor_tr("<empty>")


## The name shown for a resource in table cells, shared with collection cells.
## First non-empty of: resource_name, _to_string() (order swappable through the
## RESOURCE_LABEL_PRIORITY project setting), file name, then class name.
static func get_label(res: Resource) -> String:
	var to_string_label := _get_to_string_label(res)
	var priority: int = YardSettings.get_setting(YardSettings.RESOURCE_LABEL_PRIORITY)
	if priority == YardSettings.ResourceLabelPriority.TO_STRING_FIRST and to_string_label:
		return to_string_label
	if res.resource_name:
		return res.resource_name
	if to_string_label:
		return to_string_label
	if not res.is_built_in():
		return res.resource_path.get_file()
	return ClassUtils.get_type_name(res)


static func get_inline_summary(res: Resource) -> String:
	return "<%s> (%s)" % [get_label(res), ", ".join(get_summary_lines(res))]


static func get_summary_lines(res: Resource) -> Array[String]:
	var lines: Array[String]
	if not res.is_built_in():
		lines.append("%s" % res.resource_path)
	lines.append(editor_tr("Type: %s") % ClassUtils.get_type_name(res))
	if res is Texture2D:
		lines.append(editor_tr("Dimensions: %d × %d") % [res.get_width(), res.get_height()])
	return lines


static func create_editor(
	owner: Control,
	_rect: Rect2,
	_value: Variant,
	column: ColumnConfig,
	on_finished: Callable,
) -> Node:
	# Not a Control: the dialog belongs to the editor, so nothing shows in the table.
	var editor := PickedResourceHolder.new()
	owner.add_child(editor)

	var base_types: Array[StringName] = []
	for type_name in column.hint_string.split(",", false):
		if ClassUtils.is_valid(type_name):
			base_types.append(StringName(type_name))

	# Unlike the Quick Load button of EditorResourcePicker, popup_quick_open()
	# also calls back when the dialog is closed, with an empty path.
	var on_path_picked := func(path: String) -> void:
		if not is_instance_valid(editor) or editor.is_queued_for_deletion():
			return # The edit already ended some other way.
		if not path.is_empty():
			editor.resource = load(path)
		on_finished.call(editor.resource != null)
	EditorInterface.popup_quick_open(on_path_picked, base_types)

	return editor


static func read_editor_value(editor: Node, _column: ColumnConfig) -> Variant:
	var holder: PickedResourceHolder = editor
	return holder.resource


static func get_tooltip(value: Variant, column: ColumnConfig) -> String:
	if not value:
		return super(value, column)

	var res := value as Resource
	var lines := get_summary_lines(res)
	lines.append("%s:" % editor_tr("Properties"))
	for prop: Dictionary in res.get_property_list():
		if _can_display_property(prop):
			lines.append('    "%s": %s' % [prop.name, var_to_str(res.get(prop.name))])
	return "\n".join(lines)


## Empty unless the script overrides _to_string() and is a @tool: in the editor,
## other scripts only get a placeholder instance, which never runs it. Newlines
## are flattened since cells draw a single line.
static func _get_to_string_label(res: Resource) -> String:
	var script: Script = res.get_script()
	if not script or not script.is_tool() or not res.has_method(&"_to_string"):
		return ""
	return res.to_string().replace("\n", " ").strip_edges()


static func _can_display_property(property_info: Dictionary) -> bool:
	return (
		property_info[&"type"] not in [TYPE_CALLABLE, TYPE_SIGNAL]
		and property_info[&"usage"] & PROPERTY_USAGE_EDITOR != 0
	)


## The editor node DataTable keeps while the Quick Open dialog is up: it only
## holds the picked resource until read_editor_value() reads it back.
class PickedResourceHolder extends Node:
	var resource: Resource
