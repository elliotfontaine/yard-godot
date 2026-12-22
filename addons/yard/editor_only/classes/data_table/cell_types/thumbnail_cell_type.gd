# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/cell_type.gd"
## Cells drawn as a thumbnail followed by a text.


## The texture can be null: the text then takes the whole cell.
static func draw_thumbnail_and_text(
	canvas: CanvasItem,
	rect: Rect2,
	texture: Texture2D,
	text: String,
	font: Font,
	color: Color,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	var inner_rect := rect.grow(-2.0)
	if inner_rect.size.x <= 0.0 or inner_rect.size.y <= 0.0:
		return

	var left_margin: int = H_ALIGNMENT_MARGINS.get(HORIZONTAL_ALIGNMENT_LEFT)
	var thumbnail_width := 0.0
	if texture != null:
		var thumbnail_rect := fit_texture_rect(texture, inner_rect, true)
		thumbnail_rect.position.x += left_margin
		thumbnail_width = thumbnail_rect.size.x
		draw_filtered_texture_rect(
			canvas,
			style.pixelated_canvas_rid,
			texture,
			thumbnail_rect,
			style.frozen_width,
			resolve_texture_modulate(column, style),
		)

	var text_rect := inner_rect.grow_individual(-thumbnail_width - left_margin, 0, 0, 0)
	draw_text(canvas, text_rect, text, font, style.font_size, column.h_alignment, color)


static func fit_texture_rect(
	texture: Texture2D,
	container: Rect2,
	anchor_to_left := false,
) -> Rect2:
	var tex_size := texture.get_size()
	var tex_aspect := tex_size.x / tex_size.y
	var cell_aspect := container.size.x / container.size.y
	var thumb_size: Vector2
	if tex_aspect > cell_aspect:
		thumb_size = Vector2(container.size.x, container.size.x / tex_aspect)
	else:
		thumb_size = Vector2(container.size.y * tex_aspect, container.size.y)
	var offset_x := 0.0 if anchor_to_left else (container.size.x - thumb_size.x) / 2.0
	var offset_y := (container.size.y - thumb_size.y) / 2.0
	return Rect2(container.position + Vector2(offset_x, offset_y), thumb_size)


static func draw_filtered_texture_rect(
	canvas: CanvasItem,
	pixelated_canvas_rid: RID,
	texture: Texture2D,
	rect: Rect2,
	frozen_width: float,
	modulate := Color.WHITE,
) -> void:
	var ratio := rect.size / texture.get_size()
	if (
		minf(ratio.x, ratio.y) > 1.5 * EditorInterface.get_editor_scale()
		and rect.end.x > frozen_width
	):
		if texture is AtlasTexture:
			RenderingServer.canvas_item_add_texture_rect_region(
				pixelated_canvas_rid,
				rect,
				texture.get_rid(),
				texture.region,
				modulate,
			)
		else:
			RenderingServer.canvas_item_add_texture_rect(
				pixelated_canvas_rid,
				rect,
				texture.get_rid(),
				false,
				modulate,
			)
	else:
		canvas.draw_texture_rect(texture, rect, false, modulate)


static func resolve_texture_modulate(column: ColumnConfig, style: CellStyle) -> Color:
	return style.readonly_texture_modulate if column.read_only else Color.WHITE
