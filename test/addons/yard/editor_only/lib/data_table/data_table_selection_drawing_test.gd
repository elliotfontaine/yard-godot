# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## How the generic spreadsheet shows its selection. The cells are named as in spreadsheets: "b2" is
## in the second row of the column b. The rows are 20 pixels high, and the columns 100 wide.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)
const DataTableTextColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_text_column.gd"
)

const ALL_ROWS := "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30"

var _table: DataTable
## The cells whose text last had the color of the selected ones.
var _colored_cells: Array[String] = []


## Records the canvas items and the rects it is drawn in.
class RecordedStyle extends StyleBox:
	var canvas_items: Array[RID] = []
	var rects: Array[Rect2] = []
	## Gets "style" each time.
	var drawn_items: Array[String] = []


	func _draw(canvas_item: RID, rect: Rect2) -> void:
		canvas_items.append(canvas_item)
		rects.append(rect)
		drawn_items.append("style")


## Records the cells that it draws in the color of the selected ones.
class RecordedColumn extends DataTableTextColumn:
	var colored_cells: Array[String]


	func _draw_cell(canvas: CanvasItem, rect: Rect2, row: StringName, value: Variant) -> void:
		if get_table()._is_drawn_cell_selected:
			colored_cells.append("%s%s" % [id, row])
		super(canvas, rect, row, value)


func before_test() -> void:
	_colored_cells = []
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	_table.add_theme_constant_override(&"row_height", 20)
	_table.add_theme_constant_override(&"header_height", 20)
	var columns: Array[DataTableColumn] = []
	for id: StringName in [&"a", &"b", &"c", &"d", &"e"]:
		var column := RecordedColumn.new(id)
		column.width = 100.0
		column.colored_cells = _colored_cells
		columns.append(column)
	_table.columns = columns
	var rows: Dictionary[StringName, Dictionary] = { }
	for row in ALL_ROWS.split(" "):
		rows[StringName(row)] = { &"a": "", &"b": "", &"c": "", &"d": "", &"e": "" }
	_table.set_rows(rows)


## Selects the cells of these rows and columns. The first one is active.
func _select(rows: String, columns: String) -> void:
	_table.set_active_cell(rows.get_slice(" ", 0), columns.get_slice(" ", 0))
	var event := InputEventKey.new()
	event.keycode = KEY_RIGHT
	event.shift_pressed = true
	event.pressed = true
	_table.grab_focus()
	for _step in columns.get_slice_count(" ") - 1:
		_table._gui_input(event)
	_table.release_focus()
	_table.set_selected_rows(Array(rows.split(" ")))


func _redraw() -> void:
	await get_tree().process_frame
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame


## The rectangles drawn around the cells, as they are seen: "b2-4: left top" is the part, in the
## column b, of a rectangle around the rows 2 to 4, whose other edges are out of view.
func _get_drawn_outlines(theme_item: StringName = &"active_cell_unfocused") -> Array[String]:
	var style := RecordedStyle.new()
	_table.add_theme_stylebox_override(theme_item, style)
	await _redraw()
	style.canvas_items.clear()
	style.rects.clear()
	await _redraw()
	var outlines: Array[String] = []
	for idx in style.rects.size():
		var rect := style.rects[idx]
		for column_idx in _table._cell_canvases.size():
			if _table._cell_canvases[column_idx].get_canvas_item() != style.canvas_items[idx]:
				continue
			# What the canvas is clipped to.
			var visible_area := _table._get_visible_column_rect(column_idx)
			var visible_rect := rect.intersection(visible_area)
			var edges := PackedStringArray()
			if rect.position.x >= visible_area.position.x:
				edges.append("left")
			if rect.position.y >= visible_area.position.y:
				edges.append("top")
			if rect.end.x <= visible_area.end.x:
				edges.append("right")
			if rect.end.y <= visible_area.end.y:
				edges.append("bottom")
			outlines.append(
				"%s%s-%s: %s"
				% [
					_table.get_displayed_columns()[column_idx],
					_table.get_row_at_position(visible_rect.position + Vector2.ONE),
					_table.get_row_at_position(visible_rect.end - Vector2.ONE),
					" ".join(edges),
				],
			)
	return outlines


func test_a_rectangle_surrounds_the_selected_cells() -> void:
	_select("2 3 4", "b c d")
	assert_array(await _get_drawn_outlines()).is_equal(
		["b2-4: left top bottom", "c2-4: top bottom", "d2-4: top right bottom"],
	)
	_select("3", "c")
	assert_array(await _get_drawn_outlines()).is_equal(["c3-3: left top right bottom"])

	_table.grab_focus()
	assert_array(await _get_drawn_outlines()).is_empty()
	assert_array(await _get_drawn_outlines(&"active_cell")).is_equal(
		["c3-3: left top right bottom"],
	)
	_table.set_active_cell(&"", &"")
	assert_array(await _get_drawn_outlines(&"active_cell")).is_empty()


func test_each_group_of_adjacent_cells_has_its_rectangle() -> void:
	_select("2 3 6", "b c")
	assert_array(await _get_drawn_outlines()).is_equal(
		[
			"b2-3: left top bottom",
			"b6-6: left top bottom",
			"c2-3: top right bottom",
			"c6-6: top right bottom",
		],
	)

	# Frozen, the column goes to the left of a.
	_select("2", "b c d")
	_table.get_column(&"d").frozen = true
	assert_array(await _get_drawn_outlines()).is_equal(
		["d2-2: left top right bottom", "b2-2: left top bottom", "c2-2: top right bottom"],
	)


func test_an_active_cell_out_of_the_selection_has_its_own_rectangle() -> void:
	_select("2 3", "b c")
	_table.set_selected_rows([&"5", &"6"])
	assert_array(await _get_drawn_outlines()).is_equal(["b2-2: left top right bottom"])
	assert_array(_table._get_selection_line_rects()).contains([Rect2(0.0, 100.0, 3.0, 40.0)])
	_table.deselect_all()
	assert_array(await _get_drawn_outlines()).is_equal(["b2-2: left top right bottom"])


func test_rectangles_go_under_the_frozen_columns() -> void:
	_table.size.x = 300.0
	_table.get_column(&"a").frozen = true
	_select("2", "a b c")
	await get_tree().process_frame
	# The column b is hidden, and the left half of c.
	_table.scroll_horizontal = 150
	assert_array(await _get_drawn_outlines()).is_equal(
		["a2-2: left top bottom", "c2-2: top right bottom"],
	)

	_select("2", "b c")
	_table.scroll_horizontal = 50
	assert_array(await _get_drawn_outlines()).is_equal(
		["b2-2: top bottom", "c2-2: top right bottom"],
	)


func test_rectangles_go_out_of_the_visible_rows() -> void:
	_select(ALL_ROWS, "b")
	await get_tree().process_frame
	_table.scroll_vertical = 5.0
	assert_array(await _get_drawn_outlines()).is_equal(["b6-24: left right"])
	# Its first row is partly under the header.
	_select("6 7", "b")
	_table.scroll_vertical = 5.5
	assert_array(await _get_drawn_outlines()).is_equal(["b6-7: left right bottom"])
	_select("20 21 22 23 24", "b")
	_table.scroll_vertical = 5.0
	assert_array(await _get_drawn_outlines()).is_equal(["b20-24: left top right bottom"])


func test_the_text_of_the_selected_cells_is_colored_except_in_the_active_one() -> void:
	_select("2 3", "b c")
	await _redraw()
	_colored_cells.clear()
	await _redraw()
	assert_array(_colored_cells).is_equal(["b3", "c2", "c3"])

	# The active cell is out of the selection.
	_table.set_selected_rows([&"3", &"4"])
	await _redraw()
	_colored_cells.clear()
	await _redraw()
	assert_array(_colored_cells).is_empty()


func test_the_selected_cells_are_tinted_over_their_content() -> void:
	var style := RecordedStyle.new()
	style.drawn_items = _colored_cells
	_table.add_theme_stylebox_override(&"selected_cell", style)
	_select("2 3", "b c")
	await _redraw()
	_colored_cells.clear()
	await _redraw()
	assert_array(_colored_cells).is_equal(["b3", "style", "c2", "style", "c3", "style"])


func test_lines_mark_the_selected_rows_and_columns() -> void:
	_select("2 3 6", "b c")
	assert_array(_table._get_selection_line_rects()).is_equal(
		[
			Rect2(0.0, 40.0, 3.0, 40.0),
			Rect2(0.0, 120.0, 3.0, 20.0),
			Rect2(100.0, 17.0, 100.0, 3.0),
			Rect2(200.0, 17.0, 100.0, 3.0),
		],
	)
	assert_that(await _get_overlay_rect()).is_equal(Rect2(0.0, 17.0, 300.0, 123.0))
	_table.header_visible = false
	assert_array(_table._get_selection_line_rects()).is_equal(
		[Rect2(0.0, 20.0, 3.0, 40.0), Rect2(0.0, 100.0, 3.0, 20.0)],
	)
	for column in _table.columns:
		column.visible = false
	assert_array(_table.get_selected_rows()).is_not_empty()
	assert_bool((await _get_overlay_rect()).has_area()).is_false()


## The smallest rect that contains what is drawn over the cells.
func _get_overlay_rect() -> Rect2:
	await _redraw()
	return RenderingServer.debug_canvas_item_get_rect(_table._overlay.get_canvas_item())


func test_lines_stay_in_the_visible_part_of_the_table() -> void:
	_table.size.x = 300.0
	_table.get_column(&"a").frozen = true
	_select("1 2 3 19 20 21 22 25", "b c")
	await get_tree().process_frame
	_table.scroll_horizontal = 150
	_table.scroll_vertical = 1.5
	assert_array(_table._get_selection_line_rects()).is_equal(
		[Rect2(0.0, 20.0, 3.0, 30.0), Rect2(0.0, 350.0, 3.0, 50.0), Rect2(100.0, 17.0, 50.0, 3.0)],
	)
	# Both rows are just out of view.
	_select("1 22", "b c")
	_table.scroll_horizontal = 150
	_table.scroll_vertical = 1.5
	assert_array(_table._get_selection_line_rects()).is_equal([Rect2(100.0, 17.0, 50.0, 3.0)])
