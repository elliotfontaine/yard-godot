# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends RefCounted
## Column schema for DataTable, plus per-column dispatch to the CellType script
## responsible for it (see get_cell_type() below). This class only stores raw
## fields plus a generic cache that CellType scripts use to memoize their own
## derived data (range config, enum maps, etc.).

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const CellType := Namespace.CellType
const StringCellType := Namespace.StringCellType
const StringNameCellType := Namespace.StringNameCellType
const MultilineCellType := Namespace.MultilineCellType
const NumberCellType := Namespace.NumberCellType
const VectorCellType := Namespace.VectorCellType
const MathCellType := Namespace.MathCellType
const BooleanCellType := Namespace.BooleanCellType
const RangeCellType := Namespace.RangeCellType
const ColorCellType := Namespace.ColorCellType
const ResourceCellType := Namespace.ResourceCellType
const PathCellType := Namespace.PathCellType
const EnumCellType := Namespace.EnumCellType
const InputNameCellType := Namespace.InputNameCellType
const BitFlagsCellType := Namespace.BitFlagsCellType
const RegistryEntryCellType := Namespace.RegistryEntryCellType
const CollectionCellType := Namespace.CollectionCellType

const CELL_TYPES_PRIORITY_LIST: Array[GDScript] = [
	RangeCellType,
	BooleanCellType,
	ColorCellType,
	ResourceCellType,
	PathCellType,
	RegistryEntryCellType,
	EnumCellType,
	InputNameCellType,
	BitFlagsCellType,
	CollectionCellType,
	MultilineCellType,
	StringNameCellType,
	StringCellType,
	NumberCellType,
	VectorCellType,
	MathCellType,
]

var identifier: StringName
var header: String
var type: Variant.Type
var property_hint: PropertyHint
var hint_string: String
var class_string: String
var h_alignment: HorizontalAlignment
var custom_font_color: Color
var custom_font: Font
var minimum_width: float:
	set(value):
		minimum_width = value
		current_width = current_width
var current_width: float:
	set(value):
		current_width = max(value, minimum_width)
var frozen: bool = false
var read_only: bool = false

var _cache: Dictionary = { }
var _table_id := 0


func _init(
	p_identifier: StringName,
	p_header: String,
	p_type: Variant.Type,
	p_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
) -> void:
	identifier = p_identifier
	header = p_header
	type = p_type
	h_alignment = p_alignment
	if p_type in [TYPE_INT, TYPE_FLOAT]:
		h_alignment = HORIZONTAL_ALIGNMENT_RIGHT


#region Virtual methods

## Virtual method which can be overridden to draw a cell, with the drawing methods of
## [param canvas], [method draw_text] and [method draw_icon]. [param rect] is in the coordinates of
## [param canvas]. The background, the grid and the selection are drawn by the table.
## [br][br]
## [b]Note:[/b] Use [param value] rather than [method DataTable.get_cell_value], as it can be a
## preview of the current edit. For the fonts and colors of the table, see [method get_table].
func _draw_cell(canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	get_cell_type().draw_cell(canvas, rect, value, self)


## Virtual method which can be overridden to return the key that sorts [param value]. Must return a
## number, a [String], or an [Array] of them, compared element by element. Not called for
## [code]null[/code], which comes first in ascending order.
func _get_sort_key(value: Variant) -> Variant:
	return get_cell_type().get_sort_key(value, self)


## Virtual method which can be overridden to return the text searched by
## [member DataTable.filter_text].
func _get_filter_text(value: Variant) -> String:
	return str(get_cell_type().get_filter_key(value, self))


## Virtual method which can be overridden to return the tooltip of a cell. If empty, no tooltip is
## shown.
func _get_tooltip(_row: StringName, value: Variant) -> String:
	var cell_type := get_cell_type()
	return "" if cell_type.suppresses_tooltip() else cell_type.get_tooltip(value, self)

#endregion


#region Drawing helpers

## Draws a single line of text in [param rect], with the font size and margins of the table. Text
## that doesn't fit is trimmed with an ellipsis. Returns the area the text covers, for example to
## draw an icon next to it. The area is empty if nothing is drawn. Can only be called from
## [method _draw_cell].
## [br][br]
## If [param color] is fully transparent, uses the first color that applies:
## [member DataTable.font_readonly_color] if the column is [member read_only],
## [member DataTable.font_selected_color] if the row is selected, or else
## [member DataTable.font_color]. If [param font] is [code]null[/code], uses
## [member DataTable.font]. If [param text_alignment] is [code]-1[/code], uses the
## [member h_alignment] of the column. Otherwise, it is a [enum HorizontalAlignment] constant.
func draw_text(
	rect: Rect2,
	text: String,
	color: Color = Color.TRANSPARENT,
	font: Font = null,
	text_alignment: int = -1,
) -> Rect2:
	var table := get_table()
	if not table:
		push_error("The column is not in a table.")
		return Rect2()
	return table._draw_cell_text(self, rect, text, color, font, text_alignment)


## Draws [param texture] in [param rect], within the margins of the table, scaled to fit with its
## aspect ratio kept. Returns the area it covers, for example to draw text next to it. The area is
## empty if nothing is drawn. Can only be called from [method _draw_cell].
func draw_icon(
	rect: Rect2,
	texture: Texture2D,
	icon_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	modulate: Color = Color.WHITE,
	filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_PARENT_NODE,
) -> Rect2:
	var table := get_table()
	if not table:
		push_error("The column is not in a table.")
		return Rect2()
	return table._draw_cell_icon(self, rect, texture, icon_alignment, modulate, filter)

#endregion


## Returns the associated [DataTable] node, or [code]null[/code] if there is none.
func get_table() -> DataTable:
	return instance_from_id(_table_id) as DataTable


## Generic memoization for CellType scripts to cache their own derived data
## (parsed hint strings, etc.) without ColumnConfig having to know what it means.
func get_cached(key: StringName, compute: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = compute.call()
	return _cache[key]


## Returns the CellType script that draws/sorts/handles input for this column.
## First match wins; the order below is the dispatch priority.
func get_cell_type() -> GDScript:
	return get_cached(&"cell_type", _resolve_cell_type) as GDScript


## Like get_cell_type(), but falls back to the generic text editor (Number/
## String) for columns whose own CellType has no editor of its own (e.g. Range).
func get_editor_cell_type() -> GDScript:
	var handler := get_cell_type()
	if handler.has_editor():
		return handler
	if NumberCellType.matches(self):
		return NumberCellType
	if StringCellType.matches(self):
		return StringCellType
	return handler


func _resolve_cell_type() -> GDScript:
	for cell_type: GDScript in CELL_TYPES_PRIORITY_LIST:
		if cell_type.matches(self):
			return cell_type
	return CellType
