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
## As in the inspector's EditorSpinSlider: a thin space separates a number from its suffix,
## drawn at this opacity.
const SUFFIX_SEPARATOR := "\u2009"
const SUFFIX_ALPHA := 0.4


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


## Draws a number followed by its suffix, dimmed as in the inspector. When both don't fit, the
## number is drawn alone, cut short like any text.
static func draw_number_with_suffix(
	canvas: CanvasItem,
	rect: Rect2,
	number_text: String,
	suffix: String,
	font: Font,
	font_size: int,
	h_align: HorizontalAlignment,
	color: Color,
) -> void:
	if suffix.is_empty():
		draw_text(canvas, rect, number_text, font, font_size, h_align, color)
		return
	var suffix_text := SUFFIX_SEPARATOR + suffix
	var number_width := font.get_string_size(number_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var suffix_width := font.get_string_size(suffix_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x_margin: int = H_ALIGNMENT_MARGINS.get(h_align)
	if number_width + suffix_width > rect.size.x - absf(x_margin):
		draw_text(canvas, rect, number_text, font, font_size, h_align, color)
		return
	# With the same alignment, each part lands right where the other one ends.
	var number_rect := rect.grow_side(SIDE_RIGHT, -suffix_width)
	var suffix_rect := rect.grow_side(SIDE_LEFT, -number_width)
	draw_text(canvas, number_rect, number_text, font, font_size, h_align, color)
	draw_text(canvas, suffix_rect, suffix_text, font, font_size, h_align, get_suffix_color(color))


static func get_suffix_color(text_color: Color) -> Color:
	return Color(text_color, text_color.a * SUFFIX_ALPHA)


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


static func resolve_texture_modulate(column: ColumnConfig, style: CellStyle) -> Color:
	return style.readonly_texture_modulate if column.read_only else Color.WHITE


## The range the inspector gives a numeric column: the range hint's bounds and flags,
## and its step, else the editor's default float step (1 for integers).
static func get_range_config(column: ColumnConfig) -> Dictionary:
	return column.get_cached(
		&"range_config",
		func() -> Dictionary:
			var hint_elements := PackedStringArray()
			if column.property_hint == PROPERTY_HINT_RANGE:
				hint_elements = column.hint_string.split(",", false)
			var step := 1.0
			if hint_elements.size() > 2 and hint_elements[2].is_valid_float():
				step = hint_elements[2].to_float()
			elif column.type not in [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_VECTOR4I]:
				step = EditorInterface.get_editor_settings().get_setting(
					"interface/inspector/default_float_step",
				)
			return {
				&"min": hint_elements[0].to_float() if hint_elements.size() > 0 else 0.0,
				&"max": hint_elements[1].to_float() if hint_elements.size() > 1 else 1.0,
				&"step": step,
				&"or_greater": hint_elements.has("or_greater"),
				&"or_less": hint_elements.has("or_less"),
			},
	)


## The suffix the inspector shows after a number or vector component, read from the hint
## string whatever the hint, as the inspector does. "suffix:°C" gives " °C", the last one
## winning. Without it, "degrees" and "radians_as_degrees" give "°".
static func get_suffix(column: ColumnConfig) -> String:
	return _get_number_display(column).suffix


## Whether the inspector shows this column's radians in degrees: a float with the
## "radians_as_degrees" option ("radians" before Godot 4.2). Its range and step are in degrees.
## Other types only get the "°" suffix.
static func shows_radians_as_degrees(column: ColumnConfig) -> bool:
	return column.type == TYPE_FLOAT and _get_number_display(column).radians_as_degrees


## A stored number as the inspector shows it: in degrees for radians shown as degrees.
static func to_displayed_number(value: float, column: ColumnConfig) -> float:
	return rad_to_deg(value) if shows_radians_as_degrees(column) else value


## A number shown by the inspector as it gets stored: in radians for radians shown as degrees.
static func from_displayed_number(value: float, column: ColumnConfig) -> float:
	return deg_to_rad(value) if shows_radians_as_degrees(column) else value


static func _get_number_display(column: ColumnConfig) -> Dictionary:
	return column.get_cached(
		&"number_display",
		func() -> Dictionary:
			var suffix := ""
			var radians_as_degrees := false
			var degrees := false
			for element: String in column.hint_string.split(","):
				element = element.strip_edges()
				if element in ["radians_as_degrees", "radians"]:
					radians_as_degrees = true
				elif element == "degrees":
					degrees = true
				elif element.begins_with("suffix:"):
					suffix = " " + element.trim_prefix("suffix:").strip_edges()
			if (radians_as_degrees or degrees) and suffix.is_empty():
				suffix = "°"
			return { &"suffix": suffix, &"radians_as_degrees": radians_as_degrees },
	)


## A number as the inspector stores it: rounded to the step, counted from the range's
## minimum, and kept within the range unless the hint has "or_greater" or "or_less".
static func snap_number(value: float, column: ColumnConfig) -> float:
	var range_config := get_range_config(column)
	if column.property_hint != PROPERTY_HINT_RANGE:
		return snappedf(value, range_config.step)
	value = snappedf(value - range_config.min, range_config.step) + range_config.min
	if not range_config.or_greater:
		value = minf(value, range_config.max)
	if not range_config.or_less:
		value = maxf(value, range_config.min)
	return value


## The stored value with as many decimals as the step has, which hides float noise.
static func format_number(value: float, column: ColumnConfig) -> String:
	return String.num(value, step_decimals(get_range_config(column).step))


static func fit_texture_rect(
	texture: Texture2D,
	container: Rect2,
	anchor_to_left := false,
) -> Rect2:
	var tex_size := texture.get_size()
	var tex_aspect := tex_size.x / tex_size.y
	var cell_aspect := container.size.x / container.size.y
	var thumb_size: Vector2
	if tex_aspect > cell_aspect:
		thumb_size = Vector2(container.size.x, container.size.x / tex_aspect)
	else:
		thumb_size = Vector2(container.size.y * tex_aspect, container.size.y)
	var offset_x := 0.0 if anchor_to_left else (container.size.x - thumb_size.x) / 2.0
	var offset_y := (container.size.y - thumb_size.y) / 2.0
	return Rect2(container.position + Vector2(offset_x, offset_y), thumb_size)


static func draw_filtered_texture_rect(
	canvas: CanvasItem,
	pixelated_canvas_rid: RID,
	texture: Texture2D,
	rect: Rect2,
	frozen_width: float,
	modulate := Color.WHITE,
) -> void:
	var ratio := rect.size / texture.get_size()
	if (
		minf(ratio.x, ratio.y) > 1.5 * EditorInterface.get_editor_scale()
		and rect.end.x > frozen_width
	):
		if texture is AtlasTexture:
			RenderingServer.canvas_item_add_texture_rect_region(
				pixelated_canvas_rid,
				rect,
				texture.get_rid(),
				texture.region,
				modulate,
			)
		else:
			RenderingServer.canvas_item_add_texture_rect(
				pixelated_canvas_rid,
				rect,
				texture.get_rid(),
				false,
				modulate,
			)
	else:
		canvas.draw_texture_rect(texture, rect, false, modulate)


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


## Shared enum hint_string parser: "A,B:1,C" -> {0:"A", 1:"B", 2:"C"}. Used by
## EnumCellType directly, and by CollectionCellType after it extracts the
## relevant sub-hint from a compound array/dictionary hint_string.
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
