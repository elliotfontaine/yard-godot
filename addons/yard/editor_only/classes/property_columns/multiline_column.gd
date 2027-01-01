# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Multiline string columns (@export_multiline), edited in a TextEdit that opens below the cell.
## Enter commits the text, Shift+Enter adds a line.

const PropertyColumn := Namespace.PropertyColumn

## The height of the editor, in rows of the table.
const EDITOR_HEIGHT := 4.5


static func matches(column: PropertyColumn) -> bool:
	return column.type == TYPE_STRING and column.property_hint == PROPERTY_HINT_MULTILINE_TEXT


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var text_edit := TextEdit.new()
	text_edit.text = str(value) if value != null else ""
	text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	var initial_text := text_edit.text # Not the value: a TextEdit drops the carriage returns.
	text_edit.text_set.connect(_commit_text.bind(text_edit))
	text_edit.focus_exited.connect(
		func() -> void:
			if text_edit.text == initial_text:
				cancel_edit()
			else:
				_commit_text(text_edit)
	)
	text_edit.gui_input.connect(
		func(event: InputEvent) -> void:
			if event.is_action_pressed(&"ui_text_submit", true, true):
				text_edit.accept_event()
				if not event.is_echo(): # The Enter that opened the editor may still be held down.
					_commit_text(text_edit)
				return
			# Before Godot 4.7, a TextEdit ignores Shift+Enter.
			var key_event := event as InputEventKey
			if (
				key_event and key_event.is_action_pressed(&"ui_text_submit", true)
				and key_event.get_modifiers_mask() == KEY_MASK_SHIFT
			):
				text_edit.accept_event()
				text_edit.insert_text_at_caret("\n")
	)
	_setup_cancel_on_escape(text_edit)
	return text_edit


func _open_editor(editor: Node, rect: Rect2) -> void:
	var text_edit: TextEdit = editor
	text_edit.position = rect.position
	text_edit.size = Vector2(rect.size.x, EDITOR_HEIGHT * rect.size.y)
	text_edit.grab_focus()
	text_edit.select_all()


func _commit_text(text_edit: TextEdit) -> void:
	commit_edit(text_edit.text)
