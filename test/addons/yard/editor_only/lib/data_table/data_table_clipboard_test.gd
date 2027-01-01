# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Copying, cutting and pasting the cells of the generic spreadsheet.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)
const DataTableTextColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_text_column.gd"
)

var _table: DataTable
## The row, the column and the new value of each cell edited, "reset" without a new value.
var _edits: Array[Array] = []
var _refused: Array[Array] = []


## Holds numbers, whose text has a unit and no decimals.
class WeightColumn extends DataTableColumn:
	func _get_copied_text(value: Variant) -> String:
		return "%d kg" % value


	func _can_hold(value: Variant) -> bool:
		return value is int or value is float


	func _parse_text(text: String) -> Variant:
		var number := text.trim_suffix(" kg")
		if number.is_valid_int():
			return number.to_int()
		return null


func before_test() -> void:
	DataTable._set_clipboard("")
	_edits = []
	_refused = []
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [
		DataTableTextColumn.new(&"name"),
		WeightColumn.new(&"weight"),
		WeightColumn.new(&"stock"),
	]
	_table.columns = columns
	_set_numbered_rows()
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edits.append([edit.row, edit.column, edit.get(&"new_value", "reset")])
			for edit in refused:
				_refused.append([edit.row, edit.column, edit.new_value]),
	)


func _set_numbered_rows() -> void:
	var rows: Dictionary[StringName, Dictionary] = { }
	for number in range(1, 10):
		rows[StringName(str(number))] = {
			&"name": "Item %d" % number,
			&"weight": number,
			&"stock": 10 * number,
		}
	_table.set_rows(rows)


## Makes the cell active, then selects the rows.
func _select(rows: Array, column: StringName) -> void:
	_table.set_active_cell(rows[0], column)
	_table.set_selected_rows(rows)


## Selects the rows in the columns from one to the other. The first cell is active.
func _select_block(rows: Array, first_column: StringName, last_column: StringName) -> void:
	_table.set_active_cell(rows[0], first_column)
	var displayed_columns := _table.get_displayed_columns()
	for _step in displayed_columns.find(last_column) - displayed_columns.find(first_column):
		_press_shift_and(KEY_RIGHT)
	_table.set_selected_rows(rows)


func _press_shift_and(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.shift_pressed = true
	event.pressed = true
	_table.grab_focus()
	_table._gui_input(event)


func _get_edited_rows() -> Array:
	return _edits.map(
		func(edit: Array) -> StringName:
			return edit[0],
	)


func _press(action: StringName) -> void:
	var event: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
	event.pressed = true
	_table.grab_focus()
	get_viewport().push_input(event)


func test_copy_puts_the_text_of_the_selected_cells_in_the_clipboard() -> void:
	_select([&"5", &"2"], &"weight")
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal("2 kg\n5 kg")
	assert_array(_edits).is_empty()


func test_an_active_cell_out_of_the_selection_is_copied_alone() -> void:
	_select([&"3"], &"weight")
	_table.set_selected_rows([&"1", &"2"])
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal("3 kg")


func test_copy_and_paste_do_nothing_without_an_active_cell_or_anything_to_paste() -> void:
	_select([&"1", &"2"], &"weight")
	_table.paste()
	assert_array(_edits).is_empty()
	_table.copy()
	_table.set_active_cell(&"", &"")
	_table.paste()
	_table.cut()
	assert_array(_edits).is_empty()
	assert_str(DataTable._get_clipboard()).is_equal("1 kg\n2 kg")


func test_pasted_rows_follow_the_selected_ones() -> void:
	# The rows copied, the rows selected and the rows written.
	var cases: Array[Array] = [
		[[&"1"], [&"2", &"5", &"9"], [&"2", &"5", &"9"]],
		[[&"7", &"8", &"9"], [&"1", &"2", &"3", &"4", &"5", &"6"], range(1, 7)],
		[[&"7", &"8", &"9"], [&"2"], [&"2", &"3", &"4"]],
		[[&"7", &"8", &"9"], [&"2", &"5"], [&"2", &"5", &"6"]],
		[[&"3", &"4"], [&"2", &"5", &"9"], [&"2", &"5"]],
	]
	for case in cases:
		_set_numbered_rows()
		_edits.clear()
		_select(case[0], &"stock")
		_table.copy()
		_select(case[1], &"weight")
		_table.paste()
		var expected_rows: Array = case[2].map(
			func(row: Variant) -> StringName:
				return str(row),
		)
		assert_array(_get_edited_rows()).is_equal(expected_rows)
		for row_idx in expected_rows.size():
			var copied_row: StringName = case[0][row_idx % case[0].size()]
			assert_int(_edits[row_idx][2]).is_equal(10 * int(copied_row))
		assert_array(_table.get_selected_rows()).is_equal(expected_rows)
		assert_str(_table.get_active_row()).is_equal(expected_rows[0])


func test_what_is_pasted_past_the_end_of_the_table_is_refused() -> void:
	_select([&"1", &"2", &"3"], &"weight")
	_table.copy()
	_select([&"8"], &"weight")
	_table.paste()
	assert_array(_edits).is_equal([[&"8", &"weight", 1], [&"9", &"weight", 2]])
	assert_array(_refused).is_equal([[&"", &"weight", 3]])
	assert_array(_table.get_selected_rows()).is_equal([&"8", &"9"])


func test_paste_follows_the_displayed_rows_and_leaves_the_others() -> void:
	_select([&"1", &"2", &"3"], &"stock")
	_table.copy()
	_table.sort_column = &"stock"
	_table.sort_ascending = false
	_table.filter_column = &"name"
	_table.filter_text = "item"
	_table.set_cell_value(&"5", &"name", "Hidden")
	_table.update_displayed_rows()
	_select([&"6"], &"weight")
	_table.paste()
	assert_array(_edits).is_equal(
		[[&"6", &"weight", 10], [&"4", &"weight", 20], [&"3", &"weight", 30]],
	)


func test_the_active_cell_stays_in_place_unless_it_is_out_of_what_is_pasted() -> void:
	_select([&"1"], &"weight")
	_table.copy()
	_select([&"5", &"4", &"6"], &"stock")
	_table.paste()
	assert_str(_table.get_active_row()).is_equal("5")

	_select([&"1", &"2"], &"weight")
	_table.copy()
	_select([&"6", &"4", &"5"], &"stock")
	_table.paste()
	assert_str(_table.get_active_row()).is_equal("4")
	assert_array(_table.get_selected_rows()).is_equal([&"4", &"5"])


func test_cells_keep_their_value_if_the_column_can_hold_it() -> void:
	_table.set_cell_value(&"1", &"weight", 2.5)
	_select([&"1"], &"weight")
	_table.copy()
	_select([&"2"], &"stock")
	_table.paste()
	_select([&"2"], &"name")
	_table.paste()
	assert_array(_edits).is_equal([[&"2", &"stock", 2.5], [&"2", &"name", "2 kg"]])

	_select([&"3"], &"name")
	_table.copy()
	_select([&"4"], &"weight")
	_table.paste()
	assert_int(_edits.size()).is_equal(2)
	assert_array(_refused).is_equal([[&"4", &"weight", "Item 3"]])


func test_a_refused_cell_doesnt_stop_the_others() -> void:
	DataTable._set_clipboard("7\nheavy\n9")
	_select([&"1"], &"weight")
	_table.paste()
	assert_array(_edits).is_equal([[&"1", &"weight", 7], [&"3", &"weight", 9]])
	assert_array(_refused).is_equal([[&"2", &"weight", "heavy"]])


func test_the_text_of_another_program_replaces_the_copied_cells() -> void:
	_select([&"1"], &"weight")
	_table.copy()
	DataTable._set_clipboard("42")
	_select([&"2"], &"weight")
	_table.paste()
	assert_array(_edits).is_equal([[&"2", &"weight", 42]])


func test_an_empty_text_resets_the_cells_unless_their_column_accepts_it() -> void:
	DataTable._set_clipboard("5\n\n6")
	_select([&"1"], &"weight")
	_table.paste()
	_select([&"1"], &"name")
	_table.paste()
	assert_array(_edits).is_equal(
		[
			[&"1", &"weight", 5],
			[&"2", &"weight", "reset"],
			[&"3", &"weight", 6],
			[&"1", &"name", "5"],
			[&"2", &"name", ""],
			[&"3", &"name", "6"],
		],
	)
	assert_array(_refused).is_empty()


func test_a_missing_cell_is_copied_as_an_empty_text() -> void:
	_table.set_row(&"2", { &"name": "Item 2" })
	_select([&"1", &"2"], &"weight")
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal("1 kg\n\n")
	_select([&"3"], &"weight")
	_table.paste()
	assert_array(_edits).is_equal([[&"3", &"weight", 1], [&"4", &"weight", "reset"]])


func test_texts_with_a_separator_or_a_quote_are_quoted() -> void:
	var names: Array[String] = ["a\tb", "a\nb", "say \"hi\"", "\"", "plain", "", "a\r\nb", ""]
	for idx in names.size():
		_table.set_cell_value(StringName(str(idx + 1)), &"name", names[idx])
	_select(
		range(1, 9).map(
			func(number: int) -> StringName:
				return str(number),
		),
		&"name",
	)
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal(
		"\"a\tb\"\n\"a\nb\"\n\"say \"\"hi\"\"\"\n\"\"\"\"\nplain\n\n\"a\r\nb\"\n\n",
	)

	# As in another table: only the text is left, and it has lost its carriage returns.
	_table._copied_text = "another text"
	_table.paste()
	assert_array(_edits).is_equal([[&"7", &"name", "a\nb"]])
	assert_array(_refused).is_empty()


func test_the_copied_values_are_found_back_whatever_the_line_endings() -> void:
	_table.set_cell_value(&"1", &"name", "a\r\nb")
	_select([&"1", &"2"], &"name")
	_table.copy()
	DataTable._set_clipboard(DataTable._get_clipboard().replace("\r\n", "\n").replace("\n", "\r\n"))
	_select([&"3"], &"name")
	_table.paste()
	assert_array(_edits).is_equal([[&"3", &"name", "a\r\nb"], [&"4", &"name", "Item 2"]])


func test_text_of_spreadsheets_is_read() -> void:
	# The last line ends too, lines can be shorter than the others, and a quote can be just text.
	var cases: Dictionary[String, Array] = {
		"a": [["a"]],
		"a\r\n": [["a"]],
		"a\tb\r\n\tc\r\n": [["a", "b"], ["", "c"]],
		"a\tb\nc": [["a", "b"], ["c"]],
		"\"a\tb\"\t\"c\"\"d\"\n\"\"": [["a\tb", "c\"d"], [""]],
		"\"a\" b\t\"c\n5\" d": [["\"a\" b", "\"c"], ["5\" d"]],
		"\n\n": [[""], [""]],
	}
	for text in cases:
		var rows := DataTable._parse_tsv(DataTable._with_unix_line_endings(text))
		var texts := rows.map(
			func(cells: Array) -> Array:
				return cells.map(
					func(cell: Dictionary) -> String:
						return cell.text,
				),
		)
		assert_array(texts).is_equal(cases[text])


func test_columns_are_pasted_to_the_right() -> void:
	DataTable._set_clipboard("Axe\t7\nBow\t8\nCane")
	_select([&"1"], &"name")
	_table.paste()
	assert_array(_edits).is_equal(
		[
			[&"1", &"name", "Axe"],
			[&"1", &"weight", 7],
			[&"2", &"name", "Bow"],
			[&"2", &"weight", 8],
			[&"3", &"name", "Cane"],
		],
	)
	_edits.clear()
	_select([&"1"], &"stock")
	DataTable._set_clipboard("1\t2")
	_table.paste()
	assert_array(_edits).is_equal([[&"1", &"stock", 1]])
	assert_array(_refused).is_equal([[&"1", &"", "2"]])


func test_copied_columns_are_separated_by_tabs() -> void:
	_select_block([&"1", &"3"], &"weight", &"stock")
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal("1 kg\t10 kg\n3 kg\t30 kg")


func test_a_copied_cell_fills_several_rows_and_columns() -> void:
	DataTable._set_clipboard("7")
	_select_block([&"2", &"4"], &"name", &"stock")
	_table.paste()
	assert_array(_edits).is_equal(
		[
			[&"2", &"name", "7"],
			[&"2", &"weight", 7],
			[&"2", &"stock", 7],
			[&"4", &"name", "7"],
			[&"4", &"weight", 7],
			[&"4", &"stock", 7],
		],
	)
	assert_array(_table.get_selected_columns()).is_equal([&"name", &"weight", &"stock"])


func test_pasted_columns_follow_the_selected_ones() -> void:
	# The columns that get each of the two copied texts.
	var cases: Array[Array] = [
		[&"name", &"name", [&"name", &"weight"]],
		[&"name", &"weight", [&"name", &"weight"]],
		[&"name", &"stock", [&"name", &"weight"]],
	]
	for case in cases:
		DataTable._set_clipboard("5\t6")
		_select_block([&"1"], case[0], case[1])
		_table.paste()
		assert_array(_table.get_selected_columns()).is_equal(case[2])
		assert_that(_table.get_cell_value(&"1", &"name")).is_equal("5")
		assert_that(_table.get_cell_value(&"1", &"weight")).is_equal(6)
		assert_that(_table.get_cell_value(&"1", &"stock")).is_equal(10)
		_set_numbered_rows()

	DataTable._set_clipboard("5\t6")
	_table.add_column(WeightColumn.new(&"price"))
	_table.set_row(&"1", { &"name": "", &"weight": 0, &"stock": 0, &"price": 0 })
	_edits.clear()
	_select_block([&"1"], &"name", &"price")
	_table.paste()
	assert_array(_edits).is_equal(
		[[&"1", &"name", "5"], [&"1", &"weight", 6], [&"1", &"stock", 5], [&"1", &"price", 6]],
	)


func test_the_active_cell_stays_in_the_pasted_columns() -> void:
	DataTable._set_clipboard("5\t6")
	_table.set_active_cell(&"1", &"stock")
	for _step in 2:
		_press_shift_and(KEY_LEFT)
	assert_array(_table.get_selected_columns()).is_equal([&"name", &"weight", &"stock"])
	_table.paste()
	assert_str(_table.get_active_column()).is_equal("name")
	assert_array(_table.get_selected_columns()).is_equal([&"name", &"weight"])


func test_shift_extends_what_is_pasted_from_the_active_cell() -> void:
	DataTable._set_clipboard("5\t6\n7\t8")
	_select([&"3"], &"name")
	_table.paste()
	_press_shift_and(KEY_DOWN)
	assert_array(_table.get_selected_rows()).is_equal([&"3", &"4", &"5"])
	assert_array(_table.get_selected_columns()).is_equal([&"name", &"weight"])
	_press_shift_and(KEY_RIGHT)
	assert_array(_table.get_selected_columns()).is_equal([&"name", &"weight", &"stock"])
	assert_str(_table.get_active_row()).is_equal("3")
	assert_str(_table.get_active_column()).is_equal("name")

	# The active cell is between two pasted cells.
	DataTable._set_clipboard("7")
	_select([&"5", &"4", &"6"], &"weight")
	_table.paste()
	_press_shift_and(KEY_DOWN)
	assert_array(_table.get_selected_rows()).is_equal([&"5", &"6"])


func test_cells_that_cant_be_edited_are_refused() -> void:
	_table.get_column(&"stock").read_only = true
	_select([&"1", &"2"], &"weight")
	_table.copy()
	_select([&"3"], &"stock")
	_table.paste()
	assert_array(_edits).is_empty()
	assert_array(_refused).is_equal([[&"3", &"stock", 1], [&"4", &"stock", 2]])


func test_columns_accept_nothing_by_default() -> void:
	_table.add_column(DataTableColumn.new(&"note"))
	_table.set_row(&"1", { &"note": "a" })
	_table.set_row(&"2", { &"note": "b" })
	_select([&"1"], &"note")
	_table.copy()
	assert_str(DataTable._get_clipboard()).is_equal("a")
	_select([&"2"], &"note")
	_table.paste()
	assert_array(_edits).is_empty()
	assert_array(_refused).is_equal([[&"2", &"note", "a"]])


func test_cut_copies_the_cells_then_resets_them() -> void:
	_select([&"1", &"2"], &"weight")
	_table.cut()
	assert_str(DataTable._get_clipboard()).is_equal("1 kg\n2 kg")
	assert_array(_edits).is_equal([[&"1", &"weight", "reset"], [&"2", &"weight", "reset"]])


func test_shortcuts_can_be_disabled() -> void:
	_select([&"1"], &"weight")
	_press(&"ui_copy")
	_select([&"2"], &"stock")
	_press(&"ui_paste")
	_press(&"ui_cut")
	var expected_edits: Array[Array] = [[&"2", &"stock", 1], [&"2", &"stock", "reset"]]
	assert_array(_edits).is_equal(expected_edits)

	_table.shortcut_keys_enabled = false
	_select([&"3"], &"weight")
	_press(&"ui_copy")
	_press(&"ui_cut")
	_press(&"ui_paste")
	assert_array(_edits).is_equal(expected_edits)
	assert_str(DataTable._get_clipboard()).is_equal("1 kg")
