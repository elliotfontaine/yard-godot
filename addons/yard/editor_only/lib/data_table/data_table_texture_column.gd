# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "./data_table_column.gd"
## A [DataTable] column that displays textures.
##
## Each [Texture2D] value is scaled to fit its cell, with its aspect ratio kept, and placed
## according to the [member DataTableColumn.alignment] of the column. Other values display nothing.
## Cells have no editor, so double-clicking one emits [signal DataTable.cell_activated].
## [br][br]
## The text of a texture, which sorts, filters and shows as a tooltip, is its
## [member Resource.resource_name], or else the file name of its [member Resource.resource_path].

## Filter used to draw the textures. By default, uses the [member CanvasItem.texture_filter] of the
## table. For pixel art, use [constant CanvasItem.TEXTURE_FILTER_NEAREST].
@export var texture_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_PARENT_NODE:
	set(value):
		texture_filter = value
		emit_changed()


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	if value is Texture2D:
		draw_icon(rect, value, alignment, Color.WHITE, texture_filter)


func _get_text(value: Variant) -> String:
	if value is not Texture2D:
		return ""
	var texture: Texture2D = value
	if texture.resource_name:
		return texture.resource_name
	return texture.resource_path.get_file()
