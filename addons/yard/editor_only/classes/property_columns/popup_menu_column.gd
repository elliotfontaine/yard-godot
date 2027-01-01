# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends "res://addons/yard/editor_only/classes/property_columns/property_column.gd"
## Base class of the columns edited with a PopupMenu under the cell: EnumColumn and its
## subclasses pick one of [method get_menu_choices], BitFlagsColumn checks several flags. The
## editor is a control at the origin of the table, which holds the menu, or the LineEdit that
## replaces it to type a custom value, and keeps the value being edited in its VALUE_META.

const PropertyColumn := Namespace.PropertyColumn
const Compat := Namespace.Compat

const VALUE_META := &"value"
## How long a closed menu waits for the item it closed for, which some versions of Godot
## announce after closing it.
const ITEM_DELAY := 0.05


func has_editor() -> bool:
	return true


func _create_editor(_row: StringName, value: Variant) -> Node:
	var editor := Control.new()
	editor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	editor.set_meta(VALUE_META, value)
	return editor


## Pops up the menu of [method get_menu_choices] under the cell.
func _open_editor(editor: Node, rect: Rect2) -> void:
	popup_single_choice(editor, rect, get_menu_choices(), allows_custom_value())


## Virtual method which can be overridden to return the choices of the menu: value -> label, in
## menu order.
func get_menu_choices() -> Dictionary:
	return { }


## Virtual method which can be overridden to add an empty choice and a way to type any value, as
## PROPERTY_HINT_ENUM_SUGGESTION does.
func allows_custom_value() -> bool:
	return false


## Pops up radio items, from [param choices] (value -> label, in menu order): picking one commits
## it, dismissing the menu cancels the edit. With [param allow_custom], an empty choice precedes
## the others, and a last item swaps the menu for a LineEdit to type any value. A typed value that
## isn't a choice is listed on top.
func popup_single_choice(
	editor: Control,
	rect: Rect2,
	choices: Dictionary,
	allow_custom := false,
) -> void:
	var value: Variant = _get_edited_value(editor)
	var popup_menu := PopupMenu.new()
	var text := str(value) if value != null else ""
	if allow_custom:
		if text and not choices.has(text):
			_add_radio_item(popup_menu, text, text, true)
			popup_menu.add_separator()
		_add_radio_item(popup_menu, "", "", not text)
	for choice: Variant in choices:
		_add_radio_item(popup_menu, choice, choices[choice], choice == value)
	if allow_custom:
		popup_menu.add_separator()
		popup_menu.add_icon_item(
			EditorInterface.get_editor_theme().get_icon(&"Edit", &"EditorIcons"),
			editor_tr("Custom Value"),
		)

	popup_menu.index_pressed.connect(
		func(idx: int) -> void:
			if not _is_editor_in_use(editor):
				return
			if not popup_menu.is_item_radio_checkable(idx):
				_type_custom_value(editor, popup_menu, rect, text)
				return
			commit_edit(type_convert(popup_menu.get_item_metadata(idx), type))
	)
	_popup_under_cell(popup_menu, editor, rect, cancel_edit)


## Pops up check items, from [param flags] (bit value -> label, in menu order): picking one
## toggles its bits and keeps the menu open, closing the menu commits the flags if they changed.
## Escape cancels the edit.
func popup_multiple_choice(editor: Control, rect: Rect2, flags: Dictionary) -> void:
	var initial_bitflags: int = type_convert(_get_edited_value(editor), TYPE_INT)
	var popup_menu := PopupMenu.new()
	popup_menu.hide_on_checkable_item_selection = false
	for bit: int in flags:
		popup_menu.add_check_item(flags[bit])
		popup_menu.set_item_metadata(popup_menu.item_count - 1, bit)
	_update_checked_flags(popup_menu, initial_bitflags)

	popup_menu.index_pressed.connect(
		func(idx: int) -> void:
			var bit: int = popup_menu.get_item_metadata(idx)
			var bitflags: int = type_convert(_get_edited_value(editor), TYPE_INT)
			bitflags = bitflags & ~bit if popup_menu.is_item_checked(idx) else bitflags | bit
			editor.set_meta(VALUE_META, bitflags)
			_update_checked_flags(popup_menu, bitflags)
			preview_edit(type_convert(bitflags, type))
	)
	popup_menu.window_input.connect(
		func(event: InputEvent) -> void:
			if event.is_action_pressed(&"ui_cancel"):
				cancel_edit()
	)
	_popup_under_cell(
		popup_menu,
		editor,
		rect,
		func() -> void:
			var bitflags: int = type_convert(_get_edited_value(editor), TYPE_INT)
			if bitflags == initial_bitflags:
				cancel_edit()
			else:
				commit_edit(type_convert(bitflags, type)),
	)


## As in Godot's inspector, a flag made of several bits is set only when all of them are.
static func _is_flag_set(value: int, bit: int) -> bool:
	return bit != 0 and (value & bit) == bit


static func _update_checked_flags(popup_menu: PopupMenu, value: int) -> void:
	for idx in popup_menu.item_count:
		popup_menu.set_item_checked(idx, _is_flag_set(value, popup_menu.get_item_metadata(idx)))


static func _add_radio_item(
	popup_menu: PopupMenu,
	value: Variant,
	label: String,
	checked: bool,
) -> void:
	popup_menu.add_radio_check_item(label)
	popup_menu.set_item_metadata(popup_menu.item_count - 1, value)
	popup_menu.set_item_checked(popup_menu.item_count - 1, checked)


## The value being edited. Object.set_meta() removes the metadata of a null value.
static func _get_edited_value(editor: Control) -> Variant:
	return editor.get_meta(VALUE_META) if editor.has_meta(VALUE_META) else null


## Swaps the menu for a LineEdit, to type a value that isn't one of the choices.
func _type_custom_value(editor: Control, popup_menu: PopupMenu, rect: Rect2, text: String) -> void:
	var line_edit := _create_line_edit(text, _get_edited_value(editor))
	editor.add_child(line_edit)
	line_edit.position = rect.position
	line_edit.size = rect.size
	line_edit.grab_focus()
	line_edit.select_all()
	popup_menu.queue_free()


## Opens [param popup_menu] under the cell. [param on_closed] runs once the menu is closed, unless
## the edit has ended or the menu has given way to a LineEdit.
func _popup_under_cell(
	popup_menu: PopupMenu,
	editor: Control,
	rect: Rect2,
	on_closed: Callable,
) -> void:
	popup_menu.popup_hide.connect(
		func() -> void:
			await popup_menu.get_tree().create_timer(ITEM_DELAY).timeout
			if is_instance_valid(popup_menu) and not popup_menu.is_queued_for_deletion():
				if _is_editor_in_use(editor):
					on_closed.call()
	)
	if Compat.is_engine_version_equal_or_newer(4, 7):
		popup_menu.set(&"search_bar_enabled", true)
		popup_menu.set(&"search_bar_min_item_count", 10)
	editor.add_child(popup_menu)
	# Anchored to the cell, not the mouse: editing may have started from the keyboard.
	var bottom_left := get_table().get_screen_transform() * Vector2(rect.position.x, rect.end.y)
	popup_menu.position = Vector2i(bottom_left)
	popup_menu.popup()


# SPDX-SnippetBegin
# SPDX-SnippetCopyrightText: Copyright 2022 Gennady Krupenyov (Don Tnowe) <https://github.com/don-tnowe/godot-resources-as-sheets-plugin>
#
# SPDX-License-Identifier: MIT
static func _hashed_color(text: String) -> Color:
	return Color(text.hash()) + Color(0.25, 0.25, 0.25, 1.0)
# SPDX-SnippetEnd
