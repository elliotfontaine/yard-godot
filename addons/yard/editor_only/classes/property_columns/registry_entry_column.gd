# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/enum_column.gd"
## Registry entry columns (String or StringName with Registry.PROPERTY_HINT_CUSTOM): the string ID
## of an entry, after an arrow, edited with a dropdown of the entries of the registry.

const RegistryIO := Namespace.RegistryIO

const RIGHTWARDS_ARROW := "↪"


static func matches(column: PropertyColumn) -> bool:
	return (
		column.type in [TYPE_STRING, TYPE_STRING_NAME]
		and column.property_hint == Registry.PROPERTY_HINT_CUSTOM
	)


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var text := value as String
	if not text:
		return
	var font := resolve_font()
	var table := get_table()
	var arrow_color: Color = table.get_theme_color(&"readonly_color", &"EditorProperty")
	var arrow_rect := draw_text(rect, RIGHTWARDS_ARROW, arrow_color, font)
	if not arrow_rect.has_area():
		return
	var gap := table.get_cell_margin()
	draw_text(
		rect.grow_side(SIDE_LEFT, rect.position.x - arrow_rect.end.x - gap),
		text,
		resolve_text_color(_hashed_color(text)),
		font,
	)


func _get_tooltip(row: StringName, value: Variant) -> String:
	var registry := RegistryIO.CustomHint.parse(hint_string).load_registry()
	if not registry:
		return super(row, value)

	var lines: Array[String]
	var path := registry.resource_path
	if path.is_absolute_path():
		lines.append("Registry: %s" % path.get_file())
	lines.append(super(row, value))
	return "\n".join(lines)


## The registry's string IDs in the order of its sort option, each one its own label.
func get_menu_choices() -> Dictionary:
	return _get_registry_choices(RegistryIO.CustomHint.parse(hint_string))


func allows_custom_value() -> bool:
	return RegistryIO.CustomHint.parse(hint_string).suggestion


static func _get_registry_choices(custom_hint: RegistryIO.CustomHint) -> Dictionary:
	var registry := custom_hint.load_registry()
	if not registry:
		return { }

	var choices := { }
	for string_id: StringName in RegistryIO.get_string_ids_sorted_by(registry, custom_hint.sort):
		choices[str(string_id)] = str(string_id)
	return choices
