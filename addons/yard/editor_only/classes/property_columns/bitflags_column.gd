# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/popup_menu_column.gd"
## @export_flags columns, and the layer columns (@export_flags_2d_physics and alike), whose
## flags are the layers of the Project Settings.

## Where the Project Settings name the layers of each layer hint.
const LAYER_NAMES_PATHS: Dictionary[PropertyHint, String] = {
	PROPERTY_HINT_LAYERS_2D_RENDER: "layer_names/2d_render",
	PROPERTY_HINT_LAYERS_2D_PHYSICS: "layer_names/2d_physics",
	PROPERTY_HINT_LAYERS_2D_NAVIGATION: "layer_names/2d_navigation",
	PROPERTY_HINT_LAYERS_3D_RENDER: "layer_names/3d_render",
	PROPERTY_HINT_LAYERS_3D_PHYSICS: "layer_names/3d_physics",
	PROPERTY_HINT_LAYERS_3D_NAVIGATION: "layer_names/3d_navigation",
	PROPERTY_HINT_LAYERS_AVOIDANCE: "layer_names/avoidance",
}
## Layers are the bits of a 32-bit mask.
const MAX_LAYER_COUNT := 32


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_INT and (
		column.property_hint == PROPERTY_HINT_FLAGS
		or LAYER_NAMES_PATHS.has(column.property_hint)
	)


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var font := resolve_font()
	var gap := get_table().get_cell_margin() * 2
	var remaining_rect := rect
	for key in get_selected_labels(value):
		var key_rect := draw_text(
			remaining_rect,
			key,
			resolve_text_color(_hashed_color(key)),
			font,
			HORIZONTAL_ALIGNMENT_LEFT,
		)
		if not key_rect.has_area():
			break
		remaining_rect = remaining_rect.grow_side(
			SIDE_LEFT,
			remaining_rect.position.x - key_rect.end.x - gap,
		)


func _get_sort_key(value: Variant) -> Variant:
	return str(value) # Sort on bitflags integer value.


func _get_filter_text(value: Variant) -> String:
	return " ".join(get_selected_labels(value))


## Pops up the flags under the cell, to check several of them.
func _open_editor(editor: Node, rect: Rect2) -> void:
	popup_multiple_choice(editor, rect, get_flags())


## Ordered bit value -> label pairs, cached. As in Godot's inspector, implicit values follow the
## item's position ("A,B,C:8" -> {1:"A", 2:"B", 8:"C"}), and layers go by their names in the
## Project Settings.
func get_flags() -> Dictionary:
	return get_cached(&"flags", _compute_flags) as Dictionary


## The labels of the flags set in [param value], in menu order.
func get_selected_labels(value: Variant) -> PackedStringArray:
	var flags := get_flags()
	var bitflags: int = type_convert(value, TYPE_INT)
	var labels := PackedStringArray()
	for bit: int in flags:
		if _is_flag_set(bitflags, bit):
			labels.append(flags[bit])
	return labels


func _compute_flags() -> Dictionary:
	if LAYER_NAMES_PATHS.has(property_hint):
		return _get_layer_flags(LAYER_NAMES_PATHS[property_hint])
	return _parse_flags(hint_string)


static func _parse_flags(flags_hint_string: String) -> Dictionary:
	var flags := { }
	var idx := 0
	for entry: String in flags_hint_string.split(",", false):
		var colon := entry.rfind(":")
		if colon == -1:
			flags[1 << idx] = entry
		else:
			flags[entry.substr(colon + 1).to_int()] = entry.substr(0, colon)
		idx += 1
	return flags


## Every layer the Project Settings have under `layer_names_path` (20 for render layers, else
## 32). As in the inspector, a layer without a name goes by its number: "Layer 3".
static func _get_layer_flags(layer_names_path: String) -> Dictionary:
	var flags := { }
	for idx: int in MAX_LAYER_COUNT:
		var setting := "%s/layer_%d" % [layer_names_path, idx + 1]
		if not ProjectSettings.has_setting(setting):
			break
		var layer_name: String = ProjectSettings.get_setting(setting)
		flags[1 << idx] = layer_name if layer_name else editor_tr("Layer %d") % (idx + 1)
	return flags
