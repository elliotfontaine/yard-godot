# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/thumbnail_column.gd"
## Path/file columns, edited via Godot's own EditorFileDialog. Only the FILE
## hint gets thumbnail + invalid-UID rendering; FILE_PATH/DIR fall back to
## plain (mono-font) text.

const INVALID_UID := "uid://<invalid>"
const PROPERTY_HINT_FILE_PATH := 44 # This global scope const doesn't exist in Godot 4.4


static func matches(column: PropertyColumn) -> bool:
	return (
		column.type == TYPE_STRING
		and column.property_hint in [PROPERTY_HINT_FILE, PROPERTY_HINT_FILE_PATH, PROPERTY_HINT_DIR]
	)


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var table := get_table()
	var text := str(value) if value != null else ""
	var font := resolve_font(table.get_theme_font(&"font", &"CodeEdit"))
	if property_hint != PROPERTY_HINT_FILE:
		draw_text(rect, text, resolve_text_color(), font)
		return

	var is_invalid_uid: bool = value == INVALID_UID
	var texture: Texture2D
	var color := resolve_text_color()
	if is_invalid_uid:
		texture = table.get_theme_icon(&"FileDead", &"EditorIcons")
		color = table.get_theme_color(&"error_color", &"Editor")
	elif ResourceLoader.exists(text) and Compat.is_engine_version_equal_or_newer(4, 5):
		texture = get_thumbnail(text)
	draw_thumbnail_and_text(rect, texture, text, color, font)


func _get_tooltip(row: StringName, value: Variant) -> String:
	var path := resolve_path(str(value))
	if path.is_empty():
		return super(row, value)

	var lines: Array[String] = [path]
	var type_name := _get_file_type(path)
	if type_name:
		lines.append(editor_tr("Type: %s") % type_name)
	return "\n".join(lines)


func _can_hold(value: Variant) -> bool:
	if not super(value):
		return false
	var text := str(value)
	return text.is_empty() or _parse_text(text) == text


# The path of a file, which other programs know, rather than its UID.
func _get_copied_text(value: Variant) -> String:
	var path := resolve_path(value)
	return path if path else str(value)


func _parse_text(text: String) -> Variant:
	var path := resolve_path(text)
	var is_valid := FileAccess.file_exists(path) and _matches_filters(path)
	if property_hint == PROPERTY_HINT_DIR:
		is_valid = not path.is_empty() and DirAccess.dir_exists_absolute(path)
	if is_valid:
		return get_cell_path(path)
	return null


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var dialog := EditorFileDialog.new()
	dialog.disable_overwrite_warning = true

	if property_hint in [PROPERTY_HINT_FILE, PROPERTY_HINT_FILE_PATH]:
		dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		dialog.filters = get_file_filters()
	if property_hint in [PROPERTY_HINT_DIR]:
		dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR

	var cell_value := str(value) if value != null else ""
	if FileAccess.file_exists(cell_value):
		var current_path := Compat.ensure_path(cell_value)
		dialog.current_dir = current_path.get_base_dir()
		dialog.current_path = current_path

	var on_path_selected := func(path: String) -> void:
		_send_missed_mouse_release()
		if _is_editor_in_use(dialog):
			commit_edit(get_cell_path(path))
	dialog.dir_selected.connect(on_path_selected)
	dialog.file_selected.connect(on_path_selected)
	dialog.canceled.connect(
		func() -> void:
			if _is_editor_in_use(dialog):
				cancel_edit()
	)
	return dialog


## Pops up the file dialog in the middle of the screen.
func _open_editor(editor: Node, _rect: Rect2) -> void:
	(editor as EditorFileDialog).popup_centered_ratio(0.55)


## What a cell saves for a [param path] picked in the dialog: its UID in a file column, and the
## path with a trailing slash in a directory column.
func get_cell_path(path: String) -> String:
	match property_hint:
		PROPERTY_HINT_FILE:
			return Compat.path_to_uid(path)
		PROPERTY_HINT_DIR:
			return path.path_join("")
	return path


func _matches_filters(path: String) -> bool:
	var filters := Array(get_file_filters())
	return (
		filters.is_empty()
		or filters.any(
			func(filter: String) -> bool:
				return path.get_file().matchn(filter.get_slice(";", 0).strip_edges()),
		)
	)


## The dialog filters of a file column, as in Godot's inspector: "*.png,*.webp" from
## `@export_file("*.png", "*.webp")` gives ["*.png", "*.webp"]. A filter may name its files
## after a semicolon, as in "*.png ; PNG Images".
func get_file_filters() -> PackedStringArray:
	var filters := PackedStringArray()
	for filter: String in hint_string.split(","):
		filter = filter.strip_edges()
		if filter:
			filters.append(filter)
	return filters


# Only a resource in the cache tells its script class: loading a file on hover could be slow.
static func _get_file_type(path: String) -> String:
	if ResourceLoader.has_cached(path):
		return ClassUtils.get_type_name(load(path))
	if Engine.is_editor_hint():
		return EditorInterface.get_resource_filesystem().get_file_type(path)
	return ""
