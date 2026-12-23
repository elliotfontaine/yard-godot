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
## ColumnConfig.get_cell_type() / get_editor_cell_type() resolve which script
## applies to a given column; DataTable never names a concrete subclass.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat
const ColumnConfig := Namespace.ColumnConfig
const CellStyle := Namespace.CellStyle

const H_ALIGNMENT_MARGINS = {
	HORIZONTAL_ALIGNMENT_LEFT: 5,
	HORIZONTAL_ALIGNMENT_CENTER: 0,
	HORIZONTAL_ALIGNMENT_RIGHT: -5,
}


static func matches(_column: ColumnConfig) -> bool:
	return true


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	var text := str(value) if value != null else ""
	draw_text(
		canvas,
		rect,
		text,
		resolve_font(column, style.font),
		style.font_size,
		column.h_alignment,
		resolve_text_color(column, style),
	)


static func draw_text(
	canvas: CanvasItem,
	rect: Rect2,
	text: String,
	font: Font,
	font_size: int,
	h_align: HorizontalAlignment,
	color: Color,
) -> void:
	var line := TextLine.new()
	var x_margin: int = H_ALIGNMENT_MARGINS.get(h_align)
	var width := rect.size.x - absf(x_margin)
	var ellipsis_width := font \
			.get_string_size(line.ellipsis_char, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) \
			.x

	if width < ellipsis_width:
		return

	line.add_string(text, font, font_size)
	line.width = width
	line.alignment = h_align

	if Compat.is_engine_version_equal_or_newer(4, 6):
		var TRIM_ELLIPSIS_FORCE := ClassDB.class_get_integer_constant(
			&"TextServer",
			&"OVERRUN_TRIM_ELLIPSIS_FORCE",
		)
		line.text_overrun_behavior = TRIM_ELLIPSIS_FORCE as TextServer.OverrunBehavior
	else:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var baseline_y := get_text_baseline_y(font, font_size, rect.position.y, rect.size.y)
	var top_y := baseline_y - line.get_line_ascent()
	line.draw(canvas.get_canvas_item(), Vector2(rect.position.x + x_margin, top_y), color)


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


static func resolve_font(column: ColumnConfig, fallback_font: Font) -> Font:
	return column.custom_font if column.custom_font else fallback_font


static func resolve_text_color(
	column: ColumnConfig,
	style: CellStyle,
	override: Color = Color.TRANSPARENT,
) -> Color:
	if column.read_only:
		return style.readonly_font_color
	if override != Color.TRANSPARENT:
		return override
	if column.custom_font_color:
		return column.custom_font_color
	return style.default_font_color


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
	_column: ColumnConfig,
	_on_finished: Callable,
) -> Node:
	return null


static func read_editor_value(_editor: Node, _column: ColumnConfig) -> Variant:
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
	_column: ColumnConfig,
	_style: CellStyle,
	_state: Dictionary,
) -> Dictionary:
	return { }


static func suppresses_tooltip() -> bool:
	return false


static func get_tooltip(value: Variant, _column: ColumnConfig) -> String:
	return var_to_str(value)


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	return str(value)


static func get_filter_key(value: Variant, _column: ColumnConfig) -> Variant:
	return str(value)


## Translates through the editor's domain, where plugin.gd adds YARD's own
## translations. Cell types are static, so they can't use Object.tr().
static func editor_tr(message: StringName) -> String:
	return TranslationServer.get_or_add_domain(&"godot.editor").translate(message)
