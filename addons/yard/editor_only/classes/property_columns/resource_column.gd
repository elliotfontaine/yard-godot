# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/thumbnail_column.gd"
## Resource columns: a thumbnail + label (see get_label()), edited through the
## editor's Quick Open dialog. Picking a file commits; closing the dialog cancels.

const YardSettings := Namespace.YardSettings
const CollectionColumn := Namespace.CollectionColumn


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_OBJECT and column.property_hint == PROPERTY_HINT_RESOURCE_TYPE


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var table := get_table()
	if value is not Resource:
		draw_text(
			rect,
			editor_tr("<empty>"),
			table.get_font_readonly_color(), # Gray, so an empty slot doesn't read like typed-in text.
			resolve_font(),
		)
		return

	var res: Resource = value
	var texture: Texture2D = (
		res
		if res is Texture2D
		else get_thumbnail(res.resource_path, ClassUtils.get_type_name(res))
	)
	draw_thumbnail_and_text(rect, texture, get_label(res), resolve_text_color(), resolve_font())


func has_editor() -> bool:
	return true


func _get_sort_key(value: Variant) -> Variant:
	if value is Resource:
		return get_label(value)
	return str(value)


func _get_filter_text(value: Variant) -> String:
	if value is Resource:
		return get_label(value)
	return editor_tr("<empty>")


func _get_tooltip(row: StringName, value: Variant) -> String:
	if not value:
		return super(row, value)

	var res := value as Resource
	var lines := get_summary_lines(res)
	lines.append("%s:" % editor_tr("Properties"))
	for prop: Dictionary in res.get_property_list():
		if _can_display_property(prop):
			var text := CollectionColumn.get_inline_summary(res.get(prop.name))
			lines.append('    "%s": %s' % [prop.name, text])
	return "\n".join(lines)


# A built-in resource has no file to load: its label can't be read back.
func _get_copied_text(value: Variant) -> String:
	var res: Resource = value
	return get_label(res) if res.is_built_in() else res.resource_path


func _parse_text(text: String) -> Variant:
	var path := resolve_path(text)
	if "::" in path or not ResourceLoader.exists(path):
		return null
	var res := load(path)
	return res if _can_hold(res) else null


## Nothing shows in the table: the Quick Open dialog belongs to the editor.
func _create_editor(_row: StringName, _value: Variant) -> Node:
	return Node.new()


## Opens the Quick Open dialog on the resources of the types of the hint.
func _open_editor(editor: Node, _rect: Rect2) -> void:
	var base_types: Array[StringName] = []
	for type_name in hint_string.split(",", false):
		if ClassUtils.is_valid(type_name):
			base_types.append(StringName(type_name))

	# Unlike the Quick Load button of EditorResourcePicker, popup_quick_open()
	# also calls back when the dialog is closed, with an empty path.
	EditorInterface.popup_quick_open(
		func(path: String) -> void:
			_send_missed_mouse_release()
			if not _is_editor_in_use(editor):
				return # The edit already ended some other way.
			if path.is_empty():
				cancel_edit()
			else:
				commit_edit(load(path)),
		base_types,
	)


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
