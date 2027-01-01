# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Base class of the columns whose cells show a thumbnail followed by a text: ResourceColumn and
## PathColumn. The editor's resource previewer makes the thumbnails of the files, which the column
## keeps until its cache is updated, as when the rows change.

const PropertyColumn := Namespace.PropertyColumn
const Compat := Namespace.Compat
const AnyIcon := Namespace.AnyIcon

var _thumbnails: Dictionary[String, Texture2D] = { }
var _pending_thumbnails: Dictionary[String, bool] = { }


func _update_cache() -> void:
	super()
	_thumbnails.clear()
	_pending_thumbnails.clear()


## Draws the thumbnail, then the text after it. The texture can be null: the text then takes the
## whole cell. The arguments after [param text] are those of DataTableColumn.draw_text().
func draw_thumbnail_and_text(
	rect: Rect2,
	texture: Texture2D,
	text: String,
	color := Color.TRANSPARENT,
	font: Font = null,
) -> void:
	var inner_rect := rect.grow(-2.0)
	if not inner_rect.has_area():
		return
	var thumbnail_rect := Rect2()
	if texture:
		thumbnail_rect = draw_icon(
			inner_rect,
			texture,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_texture_modulate(),
			get_texture_filter(texture, inner_rect),
		)
	var text_rect := inner_rect
	if thumbnail_rect.has_area():
		var text_x := thumbnail_rect.end.x + get_table().get_cell_margin()
		text_rect = inner_rect.grow_side(SIDE_LEFT, inner_rect.position.x - text_x)
	draw_text(text_rect, text, color, font)


## The thumbnail of the file at [param file_path], or null until the resource previewer has
## made it: the table is then redrawn. Without a preview, the thumbnail is the icon of the class
## of the resource, [param type_name] if given.
func get_thumbnail(file_path: String, type_name: String = "") -> Texture2D:
	if _thumbnails.has(file_path):
		return _thumbnails[file_path]
	if not _pending_thumbnails.has(file_path):
		_pending_thumbnails[file_path] = true
		if type_name.is_empty():
			type_name = ClassUtils.get_type_name(load(file_path))
		var previewer := EditorInterface.get_resource_previewer()
		if not previewer.preview_invalidated.is_connected(_on_preview_invalidated):
			previewer.preview_invalidated.connect(_on_preview_invalidated)
		previewer.queue_resource_preview(
			file_path,
			self,
			&"_on_thumbnail_ready",
			{ &"file_path": file_path, &"class": type_name },
		)
	return null


## The path that [param text] stands for, as a path or as a UID. Empty if it is neither, or if no
## file has this UID.
static func resolve_path(text: String) -> String:
	if text.begins_with("uid://"):
		var has_file := ResourceUID.has_id(ResourceUID.text_to_id(text))
		return Compat.uid_to_path(text) if has_file else ""
	return text if text.begins_with("res://") else ""


func resolve_texture_modulate() -> Color:
	if read_only:
		return get_table().get_theme_color(&"icon_disabled_color", &"Button")
	return Color.WHITE


## Textures enlarged more than 1.5 times to fit in [param rect] are drawn without filtering, so
## that pixel art stays sharp.
static func get_texture_filter(texture: Texture2D, rect: Rect2) -> CanvasItem.TextureFilter:
	var ratio := rect.size / texture.get_size()
	if minf(ratio.x, ratio.y) > 1.5 * EditorInterface.get_editor_scale():
		return CanvasItem.TEXTURE_FILTER_NEAREST
	return CanvasItem.TEXTURE_FILTER_PARENT_NODE


func _on_preview_invalidated(path: String) -> void:
	_thumbnails.erase(path)


func _on_thumbnail_ready(
	file_path: String,
	preview: Texture2D,
	thumbnail_preview: Texture2D,
	userdata: Variant,
) -> void:
	if typeof(userdata) != TYPE_DICTIONARY:
		return

	var texture: Texture2D = thumbnail_preview if thumbnail_preview else preview
	if not texture:
		texture = AnyIcon.get_class_icon(userdata.get(&"class", &"Resource"))
	_thumbnails[file_path] = texture
	_pending_thumbnails.erase(file_path)

	var table := get_table()
	if not table or not table.is_inside_tree():
		return
	await table.get_tree().create_timer(0.01).timeout
	if is_instance_valid(table):
		table.queue_redraw()
