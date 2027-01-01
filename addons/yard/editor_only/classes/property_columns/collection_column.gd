# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Array/Dictionary columns. Display-only: no custom editor.

const PropertyColumn := Namespace.PropertyColumn
const EnumColumn := Namespace.EnumColumn
const ResourceColumn := Namespace.ResourceColumn

const ARRAY_TYPES := [
	TYPE_ARRAY,
	TYPE_PACKED_BYTE_ARRAY,
	TYPE_PACKED_INT32_ARRAY,
	TYPE_PACKED_INT64_ARRAY,
	TYPE_PACKED_FLOAT32_ARRAY,
	TYPE_PACKED_FLOAT64_ARRAY,
	TYPE_PACKED_STRING_ARRAY,
	TYPE_PACKED_VECTOR2_ARRAY,
	TYPE_PACKED_VECTOR3_ARRAY,
	TYPE_PACKED_VECTOR4_ARRAY,
	TYPE_PACKED_COLOR_ARRAY,
]

const MAX_SUMMARY_ELEMENTS := 10


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_DICTIONARY or column.type in ARRAY_TYPES


func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	draw_text(rect, format_collection_text(value), resolve_text_color(), resolve_font())


func _get_tooltip(_row: StringName, value: Variant) -> String:
	return _value_to_string_pretty(value, 0, _get_null_element_text())


func _get_sort_key(value: Variant) -> Variant:
	return format_collection_text(value)


func _get_filter_text(value: Variant) -> String:
	return format_collection_text(value)


## The collection on one line: its elements, or the keys and values of a dictionary, with the
## labels of an enum hint and the labels of resources. Nested collections only show their size.
func format_collection_text(collection: Variant) -> String:
	var is_dict := _is_dictionary()
	var items: Array = (collection as Dictionary).keys() if is_dict else (collection as Array)
	var keys_map: Dictionary = _get_keys_map() if _is_dict_with_enum_keys() else { }
	var values_map: Dictionary = (
		_get_values_map()
		if _is_dict_with_enum_values() or _is_array_with_enum_values()
		else { }
	)
	var null_text := _get_null_element_text()
	var parts: Array[String] = []
	for idx in items.size():
		if is_dict:
			var key: Variant = items[idx]
			var val: Variant = (collection as Dictionary)[key]
			parts.append(
				"%s: %s"
				% [
					_format_element_text(key, keys_map),
					_format_element_text(val, values_map, null_text),
				],
			)
		else:
			parts.append(_format_element_text(items[idx], values_map, null_text))

	var result := ", ".join(parts)
	return "{ %s }" % result if is_dict else "[%s]" % result


## A value of any type on one line: a collection shows its first elements, and the resources and
## the collections in it only their label and their size.
static func get_inline_summary(value: Variant) -> String:
	var is_dict := value is Dictionary
	if not is_dict and typeof(value) not in ARRAY_TYPES:
		return _format_element_text(value)

	var items: Array = (value as Dictionary).keys() if is_dict else Array(value)
	var parts: Array[String] = []
	for item: Variant in items.slice(0, MAX_SUMMARY_ELEMENTS):
		var text := _format_element_text(item)
		if is_dict:
			text += ": " + _format_element_text((value as Dictionary)[item])
		parts.append(text)
	if items.size() > MAX_SUMMARY_ELEMENTS:
		parts.append("… (+%d)" % (items.size() - MAX_SUMMARY_ELEMENTS))

	var result := ", ".join(parts)
	return "{ %s }" % result if is_dict else "[%s]" % result


func _is_dictionary() -> bool:
	return type == TYPE_DICTIONARY


func _has_dict_type_hint() -> bool:
	return _is_dictionary() and ";" in hint_string


func _is_array_with_enum_values() -> bool:
	return type == TYPE_ARRAY and hint_string and _is_enum_collection_hint(hint_string)


func _is_dict_with_enum_keys() -> bool:
	return _has_dict_type_hint() and _is_enum_collection_hint(_get_dict_key_hint_part())


func _is_dict_with_enum_values() -> bool:
	return _has_dict_type_hint() and _is_enum_collection_hint(_get_dict_value_hint_part())


## Array elements or dictionary values typed as a Resource, where null is an
## empty resource slot, as in a single Resource column.
func _holds_resources() -> bool:
	if type == TYPE_ARRAY:
		return _is_resource_collection_hint(hint_string)
	return _has_dict_type_hint() and _is_resource_collection_hint(_get_dict_value_hint_part())


func _get_null_element_text() -> String:
	return editor_tr("<empty>") if _holds_resources() else "null"


func _get_dict_key_hint_part() -> String:
	return hint_string.split(";", true, 1)[0]


func _get_dict_value_hint_part() -> String:
	return hint_string.split(";", true, 1)[1]


func _get_values_map() -> Dictionary:
	return get_cached(
		&"enum_values_map",
		EnumColumn.parse_enum_hint_string.bind(_get_enum_value_hint_string()),
	)


func _get_keys_map() -> Dictionary:
	return get_cached(
		&"enum_keys_map",
		EnumColumn.parse_enum_hint_string.bind(_get_enum_key_hint_string()),
	)


func _get_enum_value_hint_string() -> String:
	if type == TYPE_ARRAY:
		return hint_string.split(":", true, 1)[1]
	if _is_dictionary():
		return _get_dict_value_hint_part().split(":", true, 1)[1]
	return hint_string


func _get_enum_key_hint_string() -> String:
	return _get_dict_key_hint_part().split(":", true, 1)[1]


static func _is_enum_collection_hint(hint: String) -> bool:
	return hint.length() > 3 and hint[1] == "/" and int(hint[2]) == PROPERTY_HINT_ENUM


static func _is_resource_collection_hint(hint: String) -> bool:
	return hint.begins_with("%d/%d:" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE])


static func _format_element_text(
	elem: Variant,
	enum_map: Dictionary = { },
	null_text: String = "null",
) -> String:
	if elem == null:
		return null_text
	if elem is Resource:
		return "<%s>" % ResourceColumn.get_label(elem)
	if elem is Array:
		return "Array(%d)" % (elem as Array).size()
	if elem is Dictionary:
		return "Dict(%d)" % (elem as Dictionary).size()
	if elem is int and not enum_map.is_empty():
		var int_elem := elem as int
		return enum_map[int_elem] if enum_map.has(int_elem) else "?:%d" % int_elem
	return var_to_str(elem)


# SPDX-SnippetBegin
# SPDX-SnippetCopyrightText: Copyright 2025 Okxa <https://github.com/godotengine/godot-proposals/issues/538#issuecomment-2989009057>
# SPDX-SnippetCopyrightText: 2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-SnippetComment: Adapted for YARD: typed loops, formats dictionary keys of any type,
# resource summaries and empty resource slots.
#
# SPDX-License-Identifier: MIT
static func _value_to_string_pretty(
	value: Variant,
	indent_level: int = 0,
	null_text: String = "null",
) -> String:
	const INDENT: String = "    "
	var formatted: String = ""
	match typeof(value):
		var value_type when value_type in ARRAY_TYPES:
			if value.is_empty():
				formatted += "[]"
			else:
				formatted += "[\n"
				for i: int in value.size():
					formatted += (
						INDENT.repeat(indent_level + 1)
						+ _value_to_string_pretty(value[i], indent_level + 1, null_text)
						+ ("," if i < value.size() - 1 else "") + "\n"
					)
				formatted += INDENT.repeat(indent_level) + "]"
		TYPE_DICTIONARY:
			if value.is_empty():
				formatted += "{}"
			else:
				formatted += "{\n"
				var keys: Array = value.keys()
				for i: int in keys.size():
					formatted += (
						INDENT.repeat(indent_level + 1)
						+ _value_to_string_pretty(keys[i], indent_level + 1) + ": "
						+ _value_to_string_pretty(value[keys[i]], indent_level + 1, null_text)
						+ ("," if i < keys.size() - 1 else "") + "\n"
					)
				formatted += INDENT.repeat(indent_level) + "}"
		TYPE_NIL:
			formatted += null_text
		TYPE_OBJECT when value is Resource:
			formatted += ResourceColumn.get_inline_summary(value)
		_:
			formatted += var_to_str(value)
	return formatted
# SPDX-SnippetEnd
