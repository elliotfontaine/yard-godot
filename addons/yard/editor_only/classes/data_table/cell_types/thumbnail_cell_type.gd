# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd"
## Cells drawn as a thumbnail followed by a text.


## Draws the thumbnail, then the text after it. The texture can be null: the text then takes the
## whole cell. The arguments after [param text] are those of DataTableColumn.draw_text().
static func draw_thumbnail_and_text(
	column: PropertyColumn,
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
		thumbnail_rect = column.draw_icon(
			inner_rect,
			texture,
			HORIZONTAL_ALIGNMENT_LEFT,
			resolve_texture_modulate(column),
			get_texture_filter(texture, inner_rect),
		)
	var text_rect := inner_rect
	if thumbnail_rect.has_area():
		var text_x := thumbnail_rect.end.x + column.get_table().cell_margin
		text_rect = inner_rect.grow_side(SIDE_LEFT, inner_rect.position.x - text_x)
	column.draw_text(text_rect, text, color, font)


## Textures enlarged more than 1.5 times to fit in [param rect] are drawn without filtering, so
## that pixel art stays sharp.
static func get_texture_filter(texture: Texture2D, rect: Rect2) -> CanvasItem.TextureFilter:
	var ratio := rect.size / texture.get_size()
	if minf(ratio.x, ratio.y) > 1.5 * EditorInterface.get_editor_scale():
		return CanvasItem.TEXTURE_FILTER_NEAREST
	return CanvasItem.TEXTURE_FILTER_PARENT_NODE


static func resolve_texture_modulate(column: PropertyColumn) -> Color:
	if column.read_only:
		return column.get_table().get_theme_color(&"icon_disabled_color", &"Button")
	return Color.WHITE
