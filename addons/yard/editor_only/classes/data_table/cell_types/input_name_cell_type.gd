# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends "res://addons/yard/editor_only/classes/data_table/cell_types/enum_cell_type.gd"
## Input action columns (String or StringName with PROPERTY_HINT_INPUT_NAME), drawn as string
## enums and edited with a dropdown of the project's input actions, as in Godot's inspector.
## The hint string accepts the same comma-separated options as the inspector:
## "show_builtin" also lists the built-in ui_* actions, after the project's own, and
## "loose_mode" adds an empty choice and allows typing any value.

const PROPERTY_HINT_INPUT_NAME := 43 # This global scope const doesn't exist in Godot 4.4
const SHOW_BUILTIN_OPTION := "show_builtin"
const LOOSE_MODE_OPTION := "loose_mode"


static func matches(column: PropertyColumn) -> bool:
	return (
		column.property_hint == PROPERTY_HINT_INPUT_NAME
		and column.type in [TYPE_STRING, TYPE_STRING_NAME]
	)


static func create_editor(
	owner: Control,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
	on_finished: Callable,
) -> Node:
	var options := _get_options(column)
	var choices := { }
	for action: String in get_input_actions(options.has(SHOW_BUILTIN_OPTION)):
		choices[action] = action
	var loose_mode := options.has(LOOSE_MODE_OPTION)
	return popup_single_choice(owner, rect, value, column, on_finished, choices, loose_mode)


## The input actions of ProjectSettings, read on each call: they can change while the
## table is open. Built-in actions come last, and only with `include_builtin`.
static func get_input_actions(include_builtin: bool) -> PackedStringArray:
	var actions := PackedStringArray()
	var builtin_actions := PackedStringArray()
	for property: Dictionary in ProjectSettings.get_property_list():
		var setting: String = property[&"name"]
		if not setting.begins_with("input/"):
			continue
		var action := setting.trim_prefix("input/")
		if "." in action: # A feature tag override, such as "ui_cancel.macos", not an action.
			continue
		# Only the built-in actions have a default value in ProjectSettings.
		if ProjectSettings.property_get_revert(setting) != null:
			if include_builtin:
				builtin_actions.append(action)
		else:
			actions.append(action)
	actions.append_array(builtin_actions)
	return actions


static func _get_options(column: PropertyColumn) -> PackedStringArray:
	return column.hint_string.replace(" ", "").split(",", false)
