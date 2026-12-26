# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Drawing helpers of the columns of the generic spreadsheet: where text and icons go in a cell.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const ColumnConfig := Namespace.ColumnConfig

const CELL_WIDTH := 200.0
const TEXT := "abc"
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

var _table: DataTable
var _column: ColumnConfig


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_column = ColumnConfig.new(&"drawing", "Drawing", TYPE_CALLABLE)
	_column.get_cached(&"cell_type", func() -> GDScript: return CallingCellType)
	var columns: Array[ColumnConfig] = [_column]
	_table.set_columns(columns)
	_column.current_width = CELL_WIDTH


## Draws the only cell of the table with [param draw], which takes the column and the rect of the
## cell. The table draws it again at each redraw.
func _draw_cell(draw: Callable) -> void:
	var row: Dictionary[StringName, Variant] = { &"drawing": draw }
	var rows: Array[Dictionary] = [row]
	var row_ids: Array[StringName] = [&"row"]
	_table.set_data(rows, row_ids)
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame


func _get_text_width(text: String) -> float:
	return _table.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _table.font_size).x


func test_text_keeps_the_margin_at_the_edges_of_the_cell() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: ColumnConfig, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.left = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, LEFT)
			drawn.right = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, RIGHT)
			drawn.center = column.draw_text(rect, TEXT, Color.TRANSPARENT, null, CENTER),
	)
	var cell: Rect2 = drawn.cell
	var margin := _table.cell_margin
	assert_int(margin).is_greater(0)
	assert_float(drawn.left.position.x).is_equal_approx(cell.position.x + margin, 0.01)
	assert_float(drawn.left.size.x).is_equal_approx(_get_text_width(TEXT), 0.01)
	assert_float(drawn.right.end.x).is_equal_approx(cell.end.x - margin, 0.01)
	assert_float(drawn.center.get_center().x).is_equal_approx(cell.get_center().x, 0.01)
	assert_bool(cell.encloses(drawn.left)).is_true()


func test_text_has_no_margin_away_from_the_edges_of_the_cell() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: ColumnConfig, rect: Rect2) -> void:
			drawn.cell = rect
			drawn.inside = column.draw_text(
				rect.grow_individual(-20.0, 0.0, -20.0, 0.0),
				TEXT,
				Color.TRANSPARENT,
				null,
				LEFT,
			)
			drawn.in_margin = column.draw_text(
				Rect2(rect.position, Vector2(_table.cell_margin, rect.size.y)),
				TEXT,
			),
	)
	assert_float(drawn.inside.position.x).is_equal_approx(drawn.cell.position.x + 20.0, 0.01)
	assert_that(drawn.in_margin).is_equal(Rect2())


func test_text_that_does_not_fit_is_trimmed() -> void:
	var drawn := { }
	await _draw_cell(
		func(column: ColumnConfig, rect: Rect2) -> void:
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
	assert_float(drawn.long.position.x).is_equal_approx(cell.position.x + _table.cell_margin, 0.01)
	assert_float(drawn.long.size.x).is_less_equal(cell.size.x - _table.cell_margin * 2)
	assert_that(drawn.empty).is_equal(Rect2())


func test_icon_is_scaled_to_fit_within_the_margins() -> void:
	var texture := ImageTexture.create_from_image(Image.create(16, 8, false, Image.FORMAT_RGBA8))
	var drawn := { }
	await _draw_cell(
		func(column: ColumnConfig, rect: Rect2) -> void:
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
	var margin := _table.cell_margin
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
	assert_object(ColumnConfig.new(&"other", "Other", TYPE_STRING).get_table()).is_null()
	var no_columns: Array[ColumnConfig] = []
	_table.set_columns(no_columns)
	assert_object(_column.get_table()).is_null()


## Draws a cell by calling its value with the column and the rect of the cell.
class CallingCellType extends "res://addons/yard/editor_only/classes/data_table/cell_type.gd":
	static func draw_cell(
		_canvas: CanvasItem,
		rect: Rect2,
		value: Variant,
		column: ColumnConfig,
	) -> void:
		(value as Callable).call(column, rect)
