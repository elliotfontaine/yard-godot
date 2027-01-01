# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Drawing helpers of the columns of the generic spreadsheet: where text and icons go in a cell.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)

const CELL_WIDTH := 200.0
const TEXT := "abc"
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

var _table: DataTable
var _column: DataTableColumn


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	# Its _ready() anchors it to the full rect of its parent, which isn't a control here.
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	_column = CallingColumn.new(&"drawing", "Drawing")
	_column.width = CELL_WIDTH
	var columns: Array[DataTableColumn] = [_column]
	_table.columns = columns


## Draws the only cell of the table with [param draw], which takes the column and the rect of the
## cell. The table draws it again at each redraw.
func _draw_cell(draw: Callable) -> void:
	_table.set_rows({ &"row": { &"drawing": draw } })
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame


## Shows rows of 40 pixels, 9 of which fit in the table. Their cells in the first column are drawn
## with [param draw], which takes the index of the row and the rect of the cell.
func _show_rows(count: int, draw: Callable) -> void:
	_table.add_theme_constant_override(&"row_height", 40)
	_table.add_theme_constant_override(&"header_height", 40)
	await _wait_for_drawing()
	var rows: Dictionary[StringName, Dictionary] = { }
	for row in count:
		var draw_row := func(_drawn_column: DataTableColumn, rect: Rect2) -> void:
			draw.call(row, rect)
		rows[StringName(str(row))] = { &"drawing": draw_row }
	_table.set_rows(rows)
	await _wait_for_drawing()


func _sorted(rows: Array[int]) -> Array:
	var sorted_rows: Array = rows.duplicate()
	sorted_rows.sort()
	return sorted_rows


func _wait_for_drawing() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _get_text_width(text: String) -> float:
	var font_size := _table.get_font_size()
	return _table.get_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func test_text_keeps_the_margin_at_the_edges_of_the_cell() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: DataTableColumn, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.left = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, LEFT)
			drawn.right = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, RIGHT)
			drawn.center = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, CENTER),
	)
	var cell: Rect2 = drawn.cell
	var margin := _table.get_cell_margin()
	assert_int(margin).is_greater(0)
	assert_float(drawn.left.position.x).is_equal_approx(cell.position.x + margin, 0.01)
	assert_float(drawn.left.size.x).is_equal_approx(_get_text_width(TEXT), 0.01)
	assert_float(drawn.right.end.x).is_equal_approx(cell.end.x - margin, 0.01)
	assert_float(drawn.center.get_center().x).is_equal_approx(cell.get_center().x, 0.01)
	assert_bool(cell.encloses(drawn.left)).is_true()


func test_text_has_no_margin_away_from_the_edges_of_the_cell() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: DataTableColumn, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.inside = column.draw_text(
				rect.grow_individual(-20.0, 0.0, -20.0, 0.0),
				TEXT,
				Color.TRANSPARENT,
				null,
				LEFT,
			)
			drawn.in_margin = column.draw_text(
				Rect2(rect.position, Vector2(_table.get_cell_margin(), rect.size.y)),
				TEXT,
			),
	)
	assert_float(drawn.inside.position.x).is_equal_approx(drawn.cell.position.x + 20.0, 0.01)
	assert_that(drawn.in_margin).is_equal(Rect2())


func test_text_that_does_not_fit_is_trimmed() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: DataTableColumn, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.long = column.draw_text(
				rect,
				TEXT.repeat(50),
				Color.TRANSPARENT,
				null,
				LEFT,
			)
			drawn.empty = column.draw_text(rect, ""),
	)
	var cell: Rect2 = drawn.cell
	var margin := _table.get_cell_margin()
	assert_float(drawn.long.position.x).is_equal_approx(cell.position.x + margin, 0.01)
	assert_float(drawn.long.size.x).is_less_equal(cell.size.x - margin * 2)
	assert_that(drawn.empty).is_equal(Rect2())


func test_trimmed_text_shows_in_full_once_its_column_is_wide_enough() -> void:
	var long_text := TEXT.repeat(10)
	var drawn := { }
	var draw_text := func(column: DataTableColumn, rect: Rect2) -> void:
		drawn.text = column.draw_text(rect, long_text)
	_column.width = 50.0
	await _draw_cell(draw_text)
	assert_float(drawn.text.size.x).is_less(_get_text_width(long_text))

	_column.width = CELL_WIDTH * 2
	await _draw_cell(draw_text)
	assert_float(drawn.text.size.x).is_equal_approx(_get_text_width(long_text), 0.01)


func test_text_in_another_font_takes_the_width_of_that_font() -> void:
	var wide_font := FontVariation.new()
	wide_font.base_font = _table.get_font()
	wide_font.spacing_glyph = 4
	var drawn := { }
	await _draw_cell(
		func(column: DataTableColumn, rect: Rect2) -> void:
			drawn.default = column.draw_text(rect, TEXT)
			drawn.wide = column.draw_text(rect, TEXT, Color.TRANSPARENT, wide_font),
	)
	assert_float(drawn.wide.size.x).is_greater(drawn.default.size.x)


func test_text_stays_centered_vertically_when_the_font_changes() -> void:
	var font := FontVariation.new()
	font.base_font = _table.get_font()
	_table.add_theme_font_override(&"font", font)
	var drawn := { }
	var draw_text := func(column: DataTableColumn, rect: Rect2) -> void:
		drawn.cell = rect
		drawn.text = column.draw_text(rect, TEXT)
	await _draw_cell(draw_text)
	assert_float(drawn.text.get_center().y).is_equal_approx(drawn.cell.get_center().y, 0.01)

	font.spacing_top = 10
	await _draw_cell(draw_text)
	assert_float(drawn.text.get_center().y).is_equal_approx(drawn.cell.get_center().y, 0.01)


func test_icon_is_scaled_to_fit_within_the_margins() -> void:
	var texture := ImageTexture.create_from_image(Image.create(16, 8, false, Image.FORMAT_RGBA8))
	var drawn := { }
	await _draw_cell(
		func(column: DataTableColumn, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.center = column.draw_icon(rect, texture)
			drawn.left = column.draw_icon(rect, texture, LEFT)
			drawn.right = column.draw_icon(rect, texture, RIGHT)
			drawn.nearest = column.draw_icon(
				rect,
				texture,
				CENTER,
				Color.WHITE,
				CanvasItem.TEXTURE_FILTER_NEAREST,
			)
			drawn.none = column.draw_icon(rect, null),
	)
	var cell: Rect2 = drawn.cell
	var margin := _table.get_cell_margin()
	var scale := minf((cell.size.x - margin * 2) / 16.0, cell.size.y / 8.0)
	var expected := Rect2(Vector2.ZERO, Vector2(16, 8) * scale)
	expected.position = cell.get_center() - expected.size / 2.0
	assert_that(drawn.center).is_equal(expected)
	assert_that(drawn.nearest).is_equal(expected)
	assert_float(drawn.left.position.x).is_equal_approx(cell.position.x + margin, 0.01)
	assert_float(drawn.right.end.x).is_equal_approx(cell.end.x - margin, 0.01)
	assert_that(drawn.none).is_equal(Rect2())


func test_columns_know_their_table() -> void:
	assert_object(_column.get_table()).is_same(_table)
	assert_object(DataTableColumn.new(&"other", "Other").get_table()).is_null()
	var no_columns: Array[DataTableColumn] = []
	_table.columns = no_columns
	assert_object(_column.get_table()).is_null()



func test_each_cell_draws_on_its_own_canvas_which_follows_the_scroll() -> void:
	var drawn := { }
	await _show_rows(
		30,
		func(row: int, rect: Rect2) -> void:
			drawn[row] = [(_column as CallingColumn).drawn_canvas, rect],
	)
	assert_object(drawn[3][0]).is_not_same(drawn[4][0])
	for scroll: float in [0.0, 2.5]:
		_table.scroll_vertical = scroll
		await _wait_for_drawing()
		var canvas: Node2D = drawn[4][0]
		var drawn_rect: Rect2 = canvas.get_global_transform() * (drawn[4][1] as Rect2)
		assert_that(_table.get_global_transform() * _table.get_cell_rect(&"4", &"drawing")) \
				.is_equal(drawn_rect)


func test_scrolling_draws_only_the_rows_that_come_into_view() -> void:
	var drawn_rows: Array[int] = []
	await _show_rows(30, func(row: int, _rect: Rect2) -> void: drawn_rows.append(row))
	drawn_rows.clear()
	_table.queue_redraw()
	await _wait_for_drawing()
	assert_array(_sorted(drawn_rows)).is_equal(range(9))
	# Each position, with the rows that it draws.
	var steps := [[0.5, [9]], [1.0, []], [3.0, [10, 11]], [2.0, [2]], [20.0, range(20, 29)]]
	for step: Array in steps:
		drawn_rows.clear()
		_table.scroll_vertical = step[0]
		await _wait_for_drawing()
		assert_array(_sorted(drawn_rows)).override_failure_message(
			"Rows drawn after a scroll to %s: %s" % [step[0], drawn_rows],
		).is_equal(step[1])


func test_a_column_scrolled_out_of_view_is_drawn_again_if_it_changed() -> void:
	var other := CallingColumn.new(&"other", "Other")
	other.width = 2000.0
	_table.add_column(other)
	var drawn_rows: Array[int] = []
	await _show_rows(3, func(row: int, _rect: Rect2) -> void: drawn_rows.append(row))
	for is_changed: bool in [false, true]:
		_table.scroll_horizontal = 500
		await _wait_for_drawing()
		drawn_rows.clear()
		if is_changed:
			_table.queue_redraw()
			await _wait_for_drawing()
		assert_array(drawn_rows).is_empty()
		_table.scroll_horizontal = 0
		await _wait_for_drawing()
		assert_array(_sorted(drawn_rows)).is_equal(range(3) if is_changed else [])


func test_rows_that_leave_the_table_are_erased() -> void:
	var canvases: Array[Node2D] = []
	await _show_rows(
		30,
		func(_row: int, rect: Rect2) -> void:
			canvases.append((_column as CallingColumn).drawn_canvas)
			canvases[-1].draw_rect(rect, Color.RED),
	)
	canvases.clear()
	_table.queue_redraw()
	await _wait_for_drawing()
	var get_drawn_count := func() -> int:
		return canvases.filter(
			func(canvas: Node2D) -> bool:
				var item := canvas.get_canvas_item()
				return RenderingServer.debug_canvas_item_get_rect(item).has_area(),
		).size()
	assert_int(get_drawn_count.call()).is_equal(9)
	_table.clear_rows()
	await _wait_for_drawing()
	assert_int(get_drawn_count.call()).is_equal(0)


func test_a_column_can_redraw_its_cells_alone() -> void:
	var other := CallingColumn.new(&"other", "Other")
	_table.add_column(other)
	var drawn_columns: Array[StringName] = []
	var draw := func(column: DataTableColumn, _rect: Rect2) -> void:
		drawn_columns.append(column.id)
	_table.set_rows({ &"row": { &"drawing": draw, &"other": draw } })
	await get_tree().process_frame
	await get_tree().process_frame
	drawn_columns.clear()
	other.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_array(drawn_columns).is_equal([&"other"])

	_table.remove_column(&"other")
	await get_tree().process_frame
	await get_tree().process_frame
	drawn_columns.clear()
	other.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_array(drawn_columns).is_empty()


func test_drawing_is_clipped_to_the_visible_part_of_the_column() -> void:
	var frozen := DataTableColumn.new(&"frozen", "Frozen")
	frozen.width = 300.0
	frozen.frozen = true
	var wide := DataTableColumn.new(&"wide", "Wide")
	wide.width = 1000.0
	_table.add_column(frozen)
	_table.add_column(wide)
	await get_tree().process_frame
	_table.scroll_horizontal = 150
	assert_int(_table.scroll_horizontal).is_equal(150)

	var top := _table.get_header_rect(&"frozen").end.y
	var height := 400.0 - top
	assert_that(_table._get_visible_column_rect(0)).is_equal(Rect2(0.0, top, 300.0, height))
	assert_that(_table._get_visible_column_rect(1)).is_equal(Rect2(300.0, top, 50.0, height))
	assert_that(_table._get_visible_column_rect(2)).is_equal(Rect2(350.0, top, 450.0, height))
	_table.scroll_horizontal = 400
	assert_bool(_table._get_visible_column_rect(1).has_area()).is_false()


func test_mouse_motion_redraws_the_header_only_when_its_hover_changes() -> void:
	var drawn := { "cells": 0, "count": 0 }
	await _draw_cell(
		func(_drawn_column: DataTableColumn, _rect: Rect2) -> void:
			drawn.cells += 1,
	)
	_table._header_canvas.draw.connect(func() -> void: drawn.count += 1)
	var cell := _table.get_cell_rect(&"row", &"drawing")
	var header := _table.get_header_rect(&"drawing")
	var divider := Vector2(header.end.x, header.get_center().y)
	# Each position, with the number of redraws it causes.
	var motions := [
		[cell.get_center(), 0],
		[cell.get_center() + Vector2(10.0, 0.0), 0],
		[header.get_center(), 1],
		[header.get_center() + Vector2(10.0, 0.0), 0],
		[divider, 1],
		[divider + Vector2(-1.0, 0.0), 0],
		[cell.get_center(), 1],
	]
	var cell_count: int = drawn.cells
	for motion: Array in motions:
		var count_before: int = drawn.count
		var event := InputEventMouseMotion.new()
		event.position = motion[0]
		_table._gui_input(event)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_int(drawn.count - count_before).override_failure_message(
			"Redraws after a motion to %s" % motion[0],
		).is_equal(motion[1])
	assert_int(drawn.cells).is_equal(cell_count)


func test_leaving_the_table_removes_the_hover_of_a_divider() -> void:
	var drawn := { "count": 0 }
	await _draw_cell(func(_drawn_column: DataTableColumn, _rect: Rect2) -> void: pass)
	_table._header_canvas.draw.connect(func() -> void: drawn.count += 1)
	var header := _table.get_header_rect(&"drawing")
	var event := InputEventMouseMotion.new()
	event.position = Vector2(header.end.x, header.get_center().y)
	_table._gui_input(event)
	await get_tree().process_frame
	await get_tree().process_frame
	var count_before: int = drawn.count
	_table.notification(Control.NOTIFICATION_MOUSE_EXIT)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(drawn.count - count_before).is_equal(1)


## Draws a cell by calling its value with the column and the rect of the cell.
class CallingColumn extends DataTableColumn:
	var drawn_canvas: CanvasItem

	func _draw_cell(canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
		drawn_canvas = canvas
		(value as Callable).call(self, rect)
