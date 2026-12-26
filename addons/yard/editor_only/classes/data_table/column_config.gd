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
var _input_state: Dictionary = { } # Kept for the cell type between the events of an input.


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


## Virtual method which can be overridden to prevent some cells from being edited. Their text is
## then drawn with [member DataTable.font_readonly_color] by [method draw_text]. Not called if
## [member read_only] is [code]true[/code]. By default, returns [code]true[/code].
func _is_cell_editable(_row: StringName) -> bool:
	return true


## Virtual method which can be overridden to handle input on an editable cell: left mouse button
## presses, mouse events while the cell captures the mouse, and key presses while the cell is
## active. Return [code]true[/code] to prevent the table from handling the event too. The position
## of mouse events and [param rect] are local to the table. [param value] can be a preview of the
## current edit, as in [method _draw_cell].
## [br][br]
## Before passing a press, the table makes the cell active, and selects only its row unless the row
## is already selected. If the method returns [code]true[/code], the selection stays as it is. If it
## returns [code]false[/code], the press is a normal click, which selects only this row. Presses
## with [kbd]Shift[/kbd], [kbd]Ctrl[/kbd] or [kbd]Meta[/kbd] and double-clicks are not passed.
## [br][br]
## Returning [code]true[/code] for a press also starts an edit: the cell receives all mouse events
## until the button is released, even from outside of [param rect]. Call [method preview_edit] and
## [method commit_edit] to change the value. If the edit is still going on after the release, the
## table cancels it. A press that ends the edit right away with [method commit_edit], like a click
## on a check box, captures nothing.
func _cell_input(event: InputEvent, rect: Rect2, _row: StringName, value: Variant) -> bool:
	var mouse_button := event as InputEventMouseButton
	if mouse_button and mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT:
		_input_state = { }
	var result: Dictionary = get_cell_type().handle_input(event, rect, value, self, _input_state)
	if result.is_empty():
		return false
	_input_state = result.get(&"state", _input_state)
	if result.get(&"commit", false):
		commit_edit(result.get(&"value", value))
	elif result.has(&"value"):
		preview_edit(result[&"value"])
	return true


## Virtual method which can be overridden to return the node that edits a cell, such as a
## [LineEdit] or a [PopupMenu]. The table adds it as a child, then removes it and frees it when the
## edit ends. If [code]null[/code], cells have no editor.
## [br][br]
## Connect the signals of the node to [method commit_edit] and [method cancel_edit].
## [br][br]
## [b]Note:[/b] [method commit_edit] and [method cancel_edit] end the current edit of the column,
## whichever it is. A callback that can run after its edit has ended, such as the timeout of a
## [Timer] or the confirmation of a dialog, must first check that its editor is still in use, with
## [code]is_instance_valid(editor) and editor.is_inside_tree()[/code].
func _create_editor(_row: StringName, value: Variant) -> Node:
	if not get_editor_cell_type().has_editor():
		return null
	# The editor of the cell type places itself in the table: this control only holds it.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_meta(&"value", value)
	return holder


## Virtual method which can be overridden to place and focus [param editor], once it is in the tree.
## [param rect] is the cell, in the local coordinates of the table.
func _open_editor(editor: Node, rect: Rect2) -> void:
	var cell_type := get_editor_cell_type()
	var holder: Control = editor
	var on_finished := func(save_changes: bool) -> void:
		if not is_instance_valid(holder) or not holder.is_inside_tree():
			return
		if save_changes:
			var new_value: Variant = cell_type.read_editor_value(holder.get_meta(&"cell_editor"), self)
			commit_edit(type_convert(new_value, type))
		else:
			cancel_edit()
	var cell_editor: Node = cell_type.create_editor(
		holder,
		rect,
		holder.get_meta(&"value"),
		self,
		on_finished,
	)
	holder.set_meta(&"cell_editor", cell_editor)
	var preview_signal: Signal = cell_type.get_preview_signal(cell_editor)
	if not preview_signal.is_null():
		preview_signal.connect(
			func(value: Variant) -> void:
				if is_instance_valid(holder) and holder.is_inside_tree():
					preview_edit(value)
		)

#endregion


#region Editing

## Displays [param value] in the cell being edited, without saving it. The stored value is displayed
## again if the edit is canceled.
func preview_edit(value: Variant) -> void:
	var table := get_table()
	if table:
		table._preview_edit(self, value)


## Saves [param value] in the cell being edited and ends the edit. Emits
## [signal DataTable.cell_edited] if the value changed. Does nothing if no cell of this column is
## being edited. During [method _cell_input], the cell that receives the event counts as edited.
## [br][br]
## [b]Note:[/b] [param value] is saved as is. Convert it first to the type your rows hold, such as
## an [int] for a number typed in a [LineEdit].
func commit_edit(value: Variant) -> void:
	var table := get_table()
	if table:
		table._commit_edit(self, value)


## Ends the edit and restores the stored value. Does nothing if no cell of this column is being
## edited.
func cancel_edit() -> void:
	var table := get_table()
	if table:
		table._cancel_edit(self)


## Returns [code]true[/code] if the user can edit the cell, according to
## [member DataTable.editable], [member read_only] and [method _is_cell_editable].
func is_cell_editable(row: StringName) -> bool:
	var table := get_table()
	return table != null and table.editable and not read_only and _is_cell_editable(row)

#endregion


#region Drawing helpers

## Draws a single line of text in [param rect], with the font size and margins of the table. Text
## that doesn't fit is trimmed with an ellipsis. Returns the area the text covers, for example to
## draw an icon next to it. The area is empty if nothing is drawn. Can only be called from
## [method _draw_cell].
## [br][br]
## If [param color] is fully transparent, uses the first color that applies:
## [member DataTable.font_readonly_color] if the column is [member read_only] or
## [method _is_cell_editable] returns [code]false[/code], [member DataTable.font_selected_color] if
## the row is selected, or else [member DataTable.font_color]. If [param font] is
## [code]null[/code], uses [member DataTable.font]. If [param text_alignment] is [code]-1[/code],
## uses the [member h_alignment] of the column. Otherwise, it is a [enum HorizontalAlignment]
## constant.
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
