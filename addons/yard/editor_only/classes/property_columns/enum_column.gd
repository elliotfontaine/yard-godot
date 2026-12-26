# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/popup_menu_column.gd"
## Enum columns (any type with PROPERTY_HINT_ENUM / PROPERTY_HINT_ENUM_SUGGESTION), edited with
## a PopupMenu. The text color is a deterministic pseudo-random hash of the text, which replaces
## the custom font color of the column.


static func matches(column: PropertyColumn) -> bool:
	return column.property_hint == PROPERTY_HINT_ENUM or _is_suggestion(column)


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	var text: String
	if not _is_numeric(self):
		text = str(value)
	else:
		var int_value := value as int
		var choices := get_menu_choices()
		text = "%s:%s" % [choices[int_value], int_value] if choices.has(int_value) \
				else "?:%d" % int_value

	draw_text(
		rect,
		text,
		resolve_text_color(_hashed_color(text)),
		resolve_font(),
		HORIZONTAL_ALIGNMENT_CENTER,
	)


func _get_sort_key(value: Variant) -> Variant:
	if _is_numeric(self):
		return float(value)
	return str(value)


## The choices of the hint string, cached. Only numeric enums have values of their own
## ("A,B:4" -> {0:"A", 4:"B"}). String ones store the label itself.
func get_menu_choices() -> Dictionary:
	return get_cached(&"enum_choices", _parse_choices) as Dictionary


func allows_custom_value() -> bool:
	return _is_suggestion(self)


## "A,B:4,C" gives {0: "A", 4: "B", 5: "C"}.
static func parse_enum_hint_string(enum_hint_string: String) -> Dictionary[int, String]:
	var map: Dictionary[int, String] = { }
	var next_implicit := 0
	for entry: String in enum_hint_string.split(",", false):
		var colon := entry.rfind(":")
		if colon == -1:
			map[next_implicit] = entry
			next_implicit += 1
		else:
			var explicit_val := entry.substr(colon + 1).to_int()
			map[explicit_val] = entry.substr(0, colon)
			next_implicit = explicit_val + 1
	return map


func _parse_choices() -> Dictionary:
	if _is_numeric(self):
		return parse_enum_hint_string(hint_string)
	var choices := { }
	for label: String in hint_string.split(",", false):
		choices[label] = label
	return choices


static func _is_numeric(column: PropertyColumn) -> bool:
	return column.type in [TYPE_INT, TYPE_FLOAT]


static func _is_suggestion(column: PropertyColumn) -> bool:
	return (
		column.property_hint == PROPERTY_HINT_ENUM_SUGGESTION
		and column.type in [TYPE_STRING, TYPE_STRING_NAME]
	)
