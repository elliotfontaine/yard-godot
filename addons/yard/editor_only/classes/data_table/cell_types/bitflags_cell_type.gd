# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/popup_menu_cell_type.gd"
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


static func draw_cell(
	_canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
) -> void:
	var font := resolve_font(column)
	var gap := column.get_table().cell_margin * 2
	var remaining_rect := rect
	for key in _get_selected_labels(value, column):
		var key_rect := column.draw_text(
			remaining_rect,
			key,
			resolve_text_color(column, _hashed_color(key)),
			font,
			HORIZONTAL_ALIGNMENT_LEFT,
		)
		if not key_rect.has_area():
			break
		remaining_rect = remaining_rect.grow_side(
			SIDE_LEFT,
			remaining_rect.position.x - key_rect.end.x - gap,
		)


static func get_sort_key(value: Variant, _column: PropertyColumn) -> Variant:
	return str(value) # Sort on bitflags integer value.


static func get_filter_key(value: Variant, column: PropertyColumn) -> Variant:
	return " ".join(_get_selected_labels(value, column))


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
	on_finished: Callable,
) -> Node:
	return popup_multiple_choice(owner, rect, value, on_finished, _get_flags(column))


## Ordered bit value -> label pairs, cached on the column. As in Godot's inspector, implicit
## values follow the item's position ("A,B,C:8" -> {1:"A", 2:"B", 8:"C"}), and layers go by
## their names in the Project Settings.
static func _get_flags(column: PropertyColumn) -> Dictionary:
	return column.get_cached(&"flags", _compute_flags.bind(column)) as Dictionary


static func _compute_flags(column: PropertyColumn) -> Dictionary:
	if LAYER_NAMES_PATHS.has(column.property_hint):
		return _get_layer_flags(LAYER_NAMES_PATHS[column.property_hint])
	return _parse_flags(column.hint_string)


static func _parse_flags(hint_string: String) -> Dictionary:
	var flags := { }
	var idx := 0
	for entry: String in hint_string.split(",", false):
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


static func _get_selected_labels(value: Variant, column: PropertyColumn) -> PackedStringArray:
	var flags := _get_flags(column)
	var labels := PackedStringArray()
	for bit: int in flags:
		if _is_flag_set(value, bit):
			labels.append(flags[bit])
	return labels
