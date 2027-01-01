# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Number columns: the range, step and suffix hints, parsing and editing, and dragging a range.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const NumericColumn := Namespace.NumericColumn
const NumberColumn := Namespace.NumberColumn
const RangeColumn := Namespace.RangeColumn

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _table: DataTable


func _numeric_column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> NumericColumn:
	return _set_hint(NumericColumn.new(&"column", "", type), hint, hint_string)


func _number_column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> NumberColumn:
	return _set_hint(NumberColumn.new(&"column", "", type), hint, hint_string)


func _set_hint(column: PropertyColumn, hint: PropertyHint, hint_string: String) -> PropertyColumn:
	column.property_hint = hint
	column.hint_string = hint_string
	return column


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor.
func _edit(column: PropertyColumn, value: Variant) -> Node:
	_show(column, value)
	_table.edit_cell(&"row", column.id)
	return _table._editor


## Shows [param column] in a table whose only row holds [param value].
func _show(column: PropertyColumn, value: Variant) -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })


func _mouse_button(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	return event


#region Numeric

func test_step_comes_from_the_range_hint() -> void:
	var column := _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_float(column.get_range_config().step).is_equal(0.5)
	column = _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	assert_float(column.get_range_config().step).is_equal(5.0)
	assert_float(_numeric_column(TYPE_INT).get_range_config().step).is_equal(1.0)
	column = _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,or_greater")
	assert_float(column.get_range_config().step).is_equal(1.0)


@warning_ignore("unused_parameter")
func test_float_step_falls_back_to_the_inspector_default(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var default_step: float = EditorInterface.get_editor_settings().get_setting(
		"interface/inspector/default_float_step",
	)
	assert_float(_numeric_column(TYPE_FLOAT).get_range_config().step).is_equal(default_step)
	var column := _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,1,or_greater")
	assert_float(column.get_range_config().step).is_equal(default_step)


func test_format_number_shows_the_step_decimals() -> void:
	var column := _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	assert_str(column.format_number(1.23456)).is_equal("1.23")
	column = _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10,1")
	assert_str(column.format_number(7)).is_equal("7")


func test_format_number_shows_values_off_the_step_as_they_are() -> void:
	var column := _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_str(column.format_number(3)).is_equal("3")
	assert_str(column.format_number(2)).is_equal("2")
	assert_str(column.format_number(400)).is_equal("400")
	column = _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_str(column.format_number(1.3)).is_equal("1.3")


func test_suffix_comes_from_the_hint_string_whatever_the_hint() -> void:
	assert_str(_numeric_column(TYPE_FLOAT, PROPERTY_HINT_NONE, "suffix:°C").get_suffix()) \
			.is_equal(" °C")
	var column := _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,1,or_greater, suffix: %")
	assert_str(column.get_suffix()).is_equal(" %")
	assert_bool(column.get_range_config().or_greater).is_true()
	assert_str(_numeric_column(TYPE_VECTOR2, PROPERTY_HINT_NONE, "suffix:px").get_suffix()) \
			.is_equal(" px")
	assert_str(_numeric_column(TYPE_INT).get_suffix()).is_empty()


func test_degrees_options_show_a_degree_sign_unless_a_suffix_is_given() -> void:
	assert_str(_numeric_column(TYPE_INT, PROPERTY_HINT_NONE, "degrees").get_suffix()) \
			.is_equal("°")
	var column := _numeric_column(
		TYPE_FLOAT,
		PROPERTY_HINT_RANGE,
		"-180,180,0.1,radians_as_degrees",
	)
	assert_str(column.get_suffix()).is_equal("°")
	column = _numeric_column(TYPE_FLOAT, PROPERTY_HINT_NONE, "radians_as_degrees,suffix:deg")
	assert_str(column.get_suffix()).is_equal(" deg")


func test_only_floats_convert_radians_to_degrees() -> void:
	var column := _numeric_column(
		TYPE_FLOAT,
		PROPERTY_HINT_RANGE,
		"-180,180,0.1,radians_as_degrees",
	)
	assert_bool(column.shows_radians_as_degrees()).is_true()
	assert_float(column.to_displayed_number(PI)).is_equal_approx(180.0, 0.0001)
	assert_float(column.from_displayed_number(90.0)).is_equal_approx(PI / 2, 0.0001)
	column = _numeric_column(TYPE_FLOAT, PROPERTY_HINT_NONE, "radians")
	assert_bool(column.shows_radians_as_degrees()).is_true()
	column = _numeric_column(TYPE_FLOAT, PROPERTY_HINT_NONE, "degrees")
	assert_bool(column.shows_radians_as_degrees()).is_false()
	column = _numeric_column(TYPE_VECTOR2, PROPERTY_HINT_NONE, "radians_as_degrees")
	assert_bool(column.shows_radians_as_degrees()).is_false()
	assert_float(column.to_displayed_number(PI)).is_equal(PI)


func test_snap_number_counts_steps_from_the_range_minimum() -> void:
	var column := _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_float(column.snap_number(4)).is_equal(5.0)
	assert_float(column.snap_number(5.9)).is_equal(5.0)
	# Past the last step (9), the inspector stops at the maximum.
	assert_float(column.snap_number(10)).is_equal(10.0)


func test_snap_number_keeps_values_within_the_range() -> void:
	var column := _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_float(column.snap_number(20)).is_equal(10.0)
	assert_float(column.snap_number(-3)).is_equal(1.0)
	column = _numeric_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2,or_greater,or_less")
	assert_float(column.snap_number(20)).is_equal(21.0)
	assert_float(column.snap_number(-2)).is_equal(-1.0)
	# Without a step, the flags start at the third element.
	column = _numeric_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10,or_greater")
	assert_float(column.snap_number(15)).is_equal(15.0)

#endregion


#region Number

func test_number_sort_key_is_a_float() -> void:
	assert_that(_number_column(TYPE_INT)._get_sort_key(3)).is_equal(3.0)


func test_parse_editor_text() -> void:
	assert_that(_number_column(TYPE_INT).parse_editor_text("42")).is_equal(42)
	var float_column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-100,100,0.01")
	assert_that(float_column.parse_editor_text("4.5")).is_equal(4.5)
	assert_that(_number_column(TYPE_INT).parse_editor_text("abc")).is_null()
	assert_that(_number_column(TYPE_FLOAT).parse_editor_text("abc")).is_null()


func test_number_editor_edits_radians_in_degrees_like_the_inspector() -> void:
	var column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees")
	var line_edit: LineEdit = _edit(column, PI / 4)
	assert_str(line_edit.text).is_equal("45.0")
	# The range and step apply in degrees: 45.04° rounds to 45° before going back to radians.
	assert_float(column.parse_editor_text("45.04")).is_equal_approx(PI / 4, 0.0001)
	assert_float(column.parse_editor_text("400")).is_equal_approx(PI, 0.0001)


func test_int_rounds_decimal_input_like_the_inspector() -> void:
	var column := _number_column(TYPE_INT)
	assert_that(column.parse_editor_text("4.5")).is_equal(5)
	assert_that(column.parse_editor_text("2.7")).is_equal(3)
	assert_that(column.parse_editor_text("-4.5")).is_equal(-4)


func test_input_is_rounded_to_the_hint_step() -> void:
	var column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_that(column.parse_editor_text("1.3")).is_equal(1.5)
	column = _number_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	assert_that(column.parse_editor_text("12")).is_equal(10)
	column = _number_column(TYPE_INT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_that(column.parse_editor_text("4")).is_equal(5)


func test_input_is_kept_within_the_hint_range() -> void:
	var column := _number_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	assert_that(column.parse_editor_text("250")).is_equal(100)
	column = _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_that(column.parse_editor_text("-3.5")).is_equal(0.0)
	column = _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5,or_less")
	assert_that(column.parse_editor_text("-3.5")).is_equal(-3.5)


func test_number_editor_shows_floats_rounded_to_the_step_and_commits_the_number() -> void:
	var column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	var line_edit: LineEdit = _edit(column, 1.23456)
	assert_str(line_edit.text).is_equal("1.23")
	line_edit.text = "2.5"
	line_edit.text_submitted.emit(line_edit.text)
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(2.5)
	line_edit = _edit(_number_column(TYPE_INT), 42)
	assert_str(line_edit.text).is_equal("42")


func test_number_editor_cancels_text_that_is_not_a_number() -> void:
	var line_edit: LineEdit = _edit(_number_column(TYPE_INT), 42)
	line_edit.text = "abc"
	line_edit.text_submitted.emit(line_edit.text)
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(42)


func test_leaving_the_number_editor_unchanged_keeps_the_decimals_it_hides() -> void:
	var column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	var line_edit: LineEdit = _edit(column, 1.23456)
	assert_str(line_edit.text).is_equal("1.23")
	line_edit.release_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(1.23456)


func test_submitting_an_unchanged_number_keeps_the_decimals_it_hides() -> void:
	var column := _number_column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	var line_edit: LineEdit = _edit(column, 1.23456)
	line_edit.text_submitted.emit(line_edit.text)
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(1.23456)


@warning_ignore("unused_parameter")
func test_float_rounds_to_the_inspector_default_step(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# interface/inspector/default_float_step is 0.001 unless changed in the editor settings.
	var default_step: float = EditorInterface.get_editor_settings().get_setting(
		"interface/inspector/default_float_step",
	)
	var column := _number_column(TYPE_FLOAT)
	var line_edit: LineEdit = _edit(column, 1.234567891)
	assert_str(line_edit.text).is_equal(String.num(1.234567891, step_decimals(default_step)))
	assert_that(column.parse_editor_text("2.718281828")).is_equal(
		snappedf(2.718281828, default_step),
	)

#endregion


#region Range

@warning_ignore("unused_parameter")
func test_dragging_a_range_previews_the_value_then_commits_it_on_release(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column: RangeColumn = _set_hint(
		RangeColumn.new(&"column", "", TYPE_INT),
		PROPERTY_HINT_RANGE,
		"0,100,1",
	)
	_show(column, 10)
	var edits: Array = []
	_table.cells_edited.connect(
		func(changes: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in changes:
				edits.append([edit.old_value, edit.new_value])
	)
	var rect := _table.get_cell_rect(&"row", &"column")
	var start := rect.position + Vector2(rect.size.x * 0.25, rect.size.y / 2.0)
	_table._gui_input(_mouse_button(start, true))
	assert_bool(_table.is_editing()).is_true()

	# Within the dead zone, the press is only a click.
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start + Vector2(2.0, 0.0)
	_table._gui_input(motion)
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(10)

	var bar_width := rect.size.x - 8.0
	motion.position = Vector2(rect.position.x + 4.0 + bar_width * 0.75, start.y)
	_table._gui_input(motion)
	assert_array(edits).is_empty()
	_table._gui_input(_mouse_button(motion.position, false))
	assert_bool(_table.is_editing()).is_false()
	assert_array(edits).is_equal([[10, 75]])
	assert_int(typeof(_table.get_cell_value(&"row", &"column"))).is_equal(TYPE_INT)


@warning_ignore("unused_parameter")
func test_a_click_on_a_range_commits_nothing(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column: RecordedRangeColumn = _set_hint(
		RecordedRangeColumn.new(&"column", "", TYPE_INT),
		PROPERTY_HINT_RANGE,
		"0,100,1",
	)
	_show(column, 10)
	var center := _table.get_cell_rect(&"row", &"column").get_center()
	_table._gui_input(_mouse_button(center, true))
	assert_bool(_table.is_editing()).is_true()
	_table._gui_input(_mouse_button(center, false))
	assert_bool(_table.is_editing()).is_false()
	assert_array(column.committed_values).is_empty()

#endregion


## Records the values it commits: the table ignores those that change nothing.
class RecordedRangeColumn extends RangeColumn:
	var committed_values: Array = []


	func commit_edit(value: Variant) -> void:
		committed_values.append(value)
		super(value)
