# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/data_table/data_table_column.gd"
## A column of the registry table, which shows a property of the entries. The cell type picked
## from the type and the export hint of the property draws, edits, sorts and filters its cells
## (see get_cell_type()).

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

var type: Variant.Type
var property_hint: PropertyHint
var hint_string: String
var class_string: String
var custom_font_color: Color
var custom_font: Font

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
	get_cell_type().draw_cell(canvas, rect, value, self)


func _get_sort_key(value: Variant) -> Variant:
	return get_cell_type().get_sort_key(value, self)


func _get_filter_text(value: Variant) -> String:
	return str(get_cell_type().get_filter_key(value, self))


func _get_tooltip(_row: StringName, value: Variant) -> String:
	var cell_type := get_cell_type()
	return "" if cell_type.suppresses_tooltip() else cell_type.get_tooltip(value, self)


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


func _create_editor(_row: StringName, value: Variant) -> Node:
	if not get_editor_cell_type().has_editor():
		return null
	# The editor of the cell type places itself in the table: this control only holds it.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_meta(&"value", value)
	return holder


func _open_editor(editor: Node, rect: Rect2) -> void:
	var cell_type := get_editor_cell_type()
	var holder: Control = editor
	var on_finished := func(save_changes: bool) -> void:
		if not is_instance_valid(holder) or not holder.is_inside_tree():
			return
		if save_changes:
			var editor_node: Node = holder.get_meta(&"cell_editor")
			commit_edit(type_convert(cell_type.read_editor_value(editor_node, self), type))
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


func _update_cache() -> void:
	_cache.clear()


## Generic memoization for CellType scripts to cache their own derived data
## (parsed hint strings, etc.) without the column having to know what it means.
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
