# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends RefCounted
## Base class for column-type-specific cell behavior in DataTable: drawing,
## the cell editor, and type-specific input (drag, direct click, Enter key).
##
## Every method is static and no subclass is ever instantiated. They're
## referenced as plain GDScript scripts and called directly on the script reference.
## PropertyColumn.get_cell_type() / get_editor_cell_type() resolve which script
## applies to a given column; DataTable never names a concrete subclass.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat
const PropertyColumn := Namespace.PropertyColumn


static func matches(_column: PropertyColumn) -> bool:
	return true


static func draw_cell(
	_canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: PropertyColumn,
) -> void:
	var text := str(value) if value != null else ""
	column.draw_text(rect, text, resolve_text_color(column), resolve_font(column))


## The baseline that centers text vertically in a rect, the same whatever the text.
static func get_text_baseline_y(
	font: Font,
	font_size: int,
	cell_y: float,
	cell_height: float,
) -> float:
	var reference_line := TextLine.new()
	reference_line.add_string("x", font, font_size)
	var ascent := reference_line.get_line_ascent()
	var descent := reference_line.get_line_descent()
	return cell_y + (cell_height + ascent - descent) / 2.0


## The custom font of the column, else [param fallback_font]. Null means the font of the table.
static func resolve_font(column: PropertyColumn, fallback_font: Font = null) -> Font:
	return column.custom_font if column.custom_font else fallback_font


## The color of the text of a cell: the read-only color of the table if the column is read-only,
## else [param override], else the custom color of the column. Transparent otherwise, for the color
## that DataTableColumn.draw_text() picks.
static func resolve_text_color(column: PropertyColumn, override := Color.TRANSPARENT) -> Color:
	if column.read_only:
		return column.get_table().font_readonly_color
	if override.a > 0.0:
		return override
	if column.custom_font_color:
		return column.custom_font_color
	return Color.TRANSPARENT


# Editing: stateless factory. create_editor builds a fresh Node each time,
# already parented under `owner` and ready to use. DataTable keeps the
# returned Node (the only cell-editing instance that can exist at once) and
# queue_free()s it when done; read_editor_value reads the committed value back
# off that same Node.
static func has_editor() -> bool:
	return false


static func create_editor(
	_owner: Control,
	_rect: Rect2,
	_value: Variant,
	_column: PropertyColumn,
	_on_finished: Callable,
) -> Node:
	return null


static func read_editor_value(_editor: Node, _column: PropertyColumn) -> Variant:
	return null


## A signal the editor emits with its current value as only argument, for editors that leave
## the cell in view: the cell then shows that value while the edit lasts. The stored value only
## changes when the edit is saved. The default null Signal shows no preview.
static func get_preview_signal(_editor: Node) -> Signal:
	return Signal()


## Handles an InputEvent targeting this cell (press, motion while held,
## release, or a keyboard event while focused). Return `{}` to leave it
## unhandled. Return a Dictionary to claim it: &"value" (optional) applies
## immediately; &"commit" (default false) finalizes vs. keeps the
## interaction open for more events. A release must eventually commit.
## &"state" (optional) replaces the data kept for the open interaction, handed
## back as `state` on each follow-up event; it starts empty.
static func handle_input(
	_event: InputEvent,
	_rect: Rect2,
	_value: Variant,
	_column: PropertyColumn,
	_state: Dictionary,
) -> Dictionary:
	return { }


static func suppresses_tooltip() -> bool:
	return false


static func get_tooltip(value: Variant, _column: PropertyColumn) -> String:
	return var_to_str(value)


static func get_sort_key(value: Variant, _column: PropertyColumn) -> Variant:
	return str(value)


static func get_filter_key(value: Variant, _column: PropertyColumn) -> Variant:
	return str(value)


## Translates through the editor's domain, where plugin.gd adds YARD's own
## translations. Cell types are static, so they can't use Object.tr().
static func editor_tr(message: StringName) -> String:
	return TranslationServer.get_or_add_domain(&"godot.editor").translate(message)
