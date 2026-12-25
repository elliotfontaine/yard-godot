# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Parsing, sort keys, filter keys and text produced by the cell types. Drawing and editors are
## left out: they need a canvas and editor nodes.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const ColumnConfig := Namespace.ColumnConfig
const CellStyle := Namespace.CellStyle
const CellType := Namespace.CellType
const TextCellType := Namespace.TextCellType
const StringCellType := Namespace.StringCellType
const NumericCellType := Namespace.NumericCellType
const NumberCellType := Namespace.NumberCellType
const MathCellType := Namespace.MathCellType
const VectorCellType := Namespace.VectorCellType
const BooleanCellType := Namespace.BooleanCellType
const ColorCellType := Namespace.ColorCellType
const ResourceCellType := Namespace.ResourceCellType
const PathCellType := Namespace.PathCellType
const EnumCellType := Namespace.EnumCellType
const InputNameCellType := Namespace.InputNameCellType
const BitFlagsCellType := Namespace.BitFlagsCellType
const RegistryEntryCellType := Namespace.RegistryEntryCellType
const CollectionCellType := Namespace.CollectionCellType
const RegistryIO := Namespace.RegistryIO

# Custom hints have no PropertyHint member.
@warning_ignore("int_as_enum_without_match")
const REGISTRY_HINT := Registry.PROPERTY_HINT_CUSTOM as PropertyHint

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> ColumnConfig:
	var column := ColumnConfig.new(&"column", "Column", type)
	column.property_hint = hint
	column.hint_string = hint_string
	return column


## Opens a color editor whose `on_finished` calls are appended to [param saves].
func _color_editor(
	value: Color,
	column: ColumnConfig,
	saves: Array[bool],
) -> ColorCellType.EditedColor:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	return ColorCellType.create_editor(
		parent,
		Rect2(0, 0, 60, 30),
		value,
		column,
		func(save: bool) -> void:
			saves.append(save),
	)


## Does what the picker does when the user picks a color.
func _pick_color(editor: ColorCellType.EditedColor, color: Color) -> void:
	var picker := editor.button.get_picker()
	picker.color = color
	picker.color_changed.emit(color)


## Opens the editor of a vector-like cell, which saves nothing.
func _vector_editor(value: Variant, column: ColumnConfig) -> HBoxContainer:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	return VectorCellType.create_editor(
		parent,
		Rect2(0, 0, 240, 30),
		value,
		column,
		func(_save: bool) -> void:
			pass,
	)


func _field_texts(editor: HBoxContainer) -> Array[String]:
	var texts: Array[String] = []
	for line_edit: LineEdit in editor.get_children():
		texts.append(line_edit.text)
	return texts


#region CellType

func test_default_keys_are_the_value_as_text() -> void:
	var column := _column(TYPE_VECTOR2)
	assert_that(CellType.get_sort_key(Vector2(1, 2), column)).is_equal("(1.0, 2.0)")
	assert_that(CellType.get_filter_key(Vector2(1, 2), column)).is_equal("(1.0, 2.0)")
	assert_str(CellType.get_tooltip(Vector2(1, 2), column)).is_equal("Vector2(1, 2)")

#endregion


#region Text

func test_placeholder_only_applies_to_strings_like_the_inspector() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_PLACEHOLDER_TEXT, "Name")
	assert_str(TextCellType.get_placeholder(column)).is_equal("Name")
	column = _column(TYPE_STRING_NAME, PROPERTY_HINT_PLACEHOLDER_TEXT, "Id")
	assert_str(TextCellType.get_placeholder(column)).is_equal("Id")
	column = _column(TYPE_INT, PROPERTY_HINT_PLACEHOLDER_TEXT, "0")
	assert_str(TextCellType.get_placeholder(column)).is_empty()
	assert_str(TextCellType.get_placeholder(_column(TYPE_STRING, PROPERTY_HINT_NONE, "Name"))) \
			.is_empty()


func test_text_editor_shows_the_placeholder() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var column := _column(TYPE_STRING, PROPERTY_HINT_PLACEHOLDER_TEXT, "Name")
	var editor: LineEdit = StringCellType.create_editor(
		parent,
		Rect2(0, 0, 120, 30),
		"",
		column,
		func(_save: bool) -> void:
			pass,
	)
	assert_str(editor.placeholder_text).is_equal("Name")
	assert_str(editor.text).is_empty()

#endregion


#region Numeric

func test_step_comes_from_the_range_hint() -> void:
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_float(NumericCellType.get_range_config(column).step).is_equal(0.5)
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	assert_float(NumericCellType.get_range_config(column).step).is_equal(5.0)
	assert_float(NumericCellType.get_range_config(_column(TYPE_INT)).step).is_equal(1.0)
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,or_greater")
	assert_float(NumericCellType.get_range_config(column).step).is_equal(1.0)


@warning_ignore("unused_parameter")
func test_float_step_falls_back_to_the_inspector_default(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var default_step: float = EditorInterface.get_editor_settings().get_setting(
		"interface/inspector/default_float_step",
	)
	assert_float(NumericCellType.get_range_config(_column(TYPE_FLOAT)).step).is_equal(default_step)
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,1,or_greater")
	assert_float(NumericCellType.get_range_config(column).step).is_equal(default_step)


func test_format_number_shows_the_step_decimals() -> void:
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	assert_str(NumericCellType.format_number(1.23456, column)).is_equal("1.23")
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10,1")
	assert_str(NumericCellType.format_number(7, column)).is_equal("7")


func test_format_number_shows_values_off_the_step_as_they_are() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_str(NumericCellType.format_number(3, column)).is_equal("3")
	assert_str(NumericCellType.format_number(2, column)).is_equal("2")
	assert_str(NumericCellType.format_number(400, column)).is_equal("400")
	column = _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_str(NumericCellType.format_number(1.3, column)).is_equal("1.3")


func test_suffix_comes_from_the_hint_string_whatever_the_hint() -> void:
	assert_str(NumericCellType.get_suffix(_column(TYPE_FLOAT, PROPERTY_HINT_NONE, "suffix:°C"))) \
			.is_equal(" °C")
	var column := _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,1,or_greater, suffix: %")
	assert_str(NumericCellType.get_suffix(column)).is_equal(" %")
	assert_bool(NumericCellType.get_range_config(column).or_greater).is_true()
	assert_str(NumericCellType.get_suffix(_column(TYPE_VECTOR2, PROPERTY_HINT_NONE, "suffix:px"))) \
			.is_equal(" px")
	assert_str(NumericCellType.get_suffix(_column(TYPE_INT))).is_empty()


func test_degrees_options_show_a_degree_sign_unless_a_suffix_is_given() -> void:
	assert_str(NumericCellType.get_suffix(_column(TYPE_INT, PROPERTY_HINT_NONE, "degrees"))) \
			.is_equal("°")
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees")
	assert_str(NumericCellType.get_suffix(column)).is_equal("°")
	column = _column(TYPE_FLOAT, PROPERTY_HINT_NONE, "radians_as_degrees,suffix:deg")
	assert_str(NumericCellType.get_suffix(column)).is_equal(" deg")


func test_only_floats_convert_radians_to_degrees() -> void:
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees")
	assert_bool(NumericCellType.shows_radians_as_degrees(column)).is_true()
	assert_float(NumericCellType.to_displayed_number(PI, column)).is_equal_approx(180.0, 0.0001)
	assert_float(NumericCellType.from_displayed_number(90.0, column)) \
			.is_equal_approx(PI / 2, 0.0001)
	column = _column(TYPE_FLOAT, PROPERTY_HINT_NONE, "radians")
	assert_bool(NumericCellType.shows_radians_as_degrees(column)).is_true()
	column = _column(TYPE_FLOAT, PROPERTY_HINT_NONE, "degrees")
	assert_bool(NumericCellType.shows_radians_as_degrees(column)).is_false()
	column = _column(TYPE_VECTOR2, PROPERTY_HINT_NONE, "radians_as_degrees")
	assert_bool(NumericCellType.shows_radians_as_degrees(column)).is_false()
	assert_float(NumericCellType.to_displayed_number(PI, column)).is_equal(PI)


func test_snap_number_counts_steps_from_the_range_minimum() -> void:
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_float(NumericCellType.snap_number(4, column)).is_equal(5.0)
	assert_float(NumericCellType.snap_number(5.9, column)).is_equal(5.0)
	# Past the last step (9), the inspector stops at the maximum.
	assert_float(NumericCellType.snap_number(10, column)).is_equal(10.0)


func test_snap_number_keeps_values_within_the_range() -> void:
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_float(NumericCellType.snap_number(20, column)).is_equal(10.0)
	assert_float(NumericCellType.snap_number(-3, column)).is_equal(1.0)
	column = _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,10,2,or_greater,or_less")
	assert_float(NumericCellType.snap_number(20, column)).is_equal(21.0)
	assert_float(NumericCellType.snap_number(-2, column)).is_equal(-1.0)
	# Without a step, the flags start at the third element.
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10,or_greater")
	assert_float(NumericCellType.snap_number(15, column)).is_equal(15.0)

#endregion


#region Number and boolean

func test_numeric_sort_key_is_a_float() -> void:
	assert_that(NumberCellType.get_sort_key(3, _column(TYPE_INT))).is_equal(3.0)


func test_numeric_read_editor_value() -> void:
	var line_edit: LineEdit = auto_free(LineEdit.new())
	line_edit.text = "42"
	assert_that(NumberCellType.read_editor_value(line_edit, _column(TYPE_INT))).is_equal(42)
	line_edit.text = "4.5"
	var float_column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-100,100,0.01")
	assert_that(NumberCellType.read_editor_value(line_edit, float_column)).is_equal(4.5)
	line_edit.text = "abc"
	assert_that(NumberCellType.read_editor_value(line_edit, _column(TYPE_INT))).is_null()
	assert_that(NumberCellType.read_editor_value(line_edit, _column(TYPE_FLOAT))).is_null()


func test_numeric_edits_radians_in_degrees_like_the_inspector() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var on_finished := func(_save: bool) -> void:
		pass
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "-180,180,0.1,radians_as_degrees")
	var rect := Rect2(0, 0, 120, 30)
	var editor: LineEdit = NumberCellType.create_editor(parent, rect, PI / 4, column, on_finished)
	assert_str(editor.text).is_equal("45.0")
	# The range and step apply in degrees: 45.04° rounds to 45° before going back to radians.
	editor.text = "45.04"
	assert_float(NumberCellType.read_editor_value(editor, column)).is_equal_approx(PI / 4, 0.0001)
	editor.text = "400"
	assert_float(NumberCellType.read_editor_value(editor, column)).is_equal_approx(PI, 0.0001)


func test_numeric_int_rounds_decimal_input_like_the_inspector() -> void:
	var line_edit: LineEdit = auto_free(LineEdit.new())
	var column := _column(TYPE_INT)
	line_edit.text = "4.5"
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(5)
	line_edit.text = "2.7"
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(3)
	line_edit.text = "-4.5"
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(-4)


func test_numeric_rounds_input_to_the_hint_step() -> void:
	var line_edit: LineEdit = auto_free(LineEdit.new())
	line_edit.text = "1.3"
	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(1.5)
	line_edit.text = "12"
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(10)
	line_edit.text = "4"
	column = _column(TYPE_INT, PROPERTY_HINT_RANGE, "1,10,2")
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(5)


func test_numeric_keeps_input_within_the_hint_range() -> void:
	var line_edit: LineEdit = auto_free(LineEdit.new())
	var column := _column(TYPE_INT, PROPERTY_HINT_RANGE, "0,100,5")
	line_edit.text = "250"
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(100)
	line_edit.text = "-3.5"
	column = _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5")
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(0.0)
	column = _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.5,or_less")
	assert_that(NumberCellType.read_editor_value(line_edit, column)).is_equal(-3.5)


func test_numeric_editor_shows_floats_rounded_to_the_step() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var rect := Rect2(0, 0, 120, 30)
	var on_finished := func(_save: bool) -> void:
		pass

	var column := _column(TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.01")
	var editor: LineEdit = NumberCellType.create_editor(parent, rect, 1.23456, column, on_finished)
	assert_str(editor.text).is_equal("1.23")
	editor = NumberCellType.create_editor(parent, rect, 42, _column(TYPE_INT), on_finished)
	assert_str(editor.text).is_equal("42")


@warning_ignore("unused_parameter")
func test_numeric_float_rounds_to_the_inspector_default_step(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var on_finished := func(_save: bool) -> void:
		pass

	# interface/inspector/default_float_step is 0.001 unless changed in the editor settings.
	var default_step: float = EditorInterface.get_editor_settings().get_setting(
		"interface/inspector/default_float_step",
	)
	var column := _column(TYPE_FLOAT)
	var editor: LineEdit = NumberCellType.create_editor(
		parent,
		Rect2(0, 0, 120, 30),
		1.234567891,
		column,
		on_finished,
	)
	assert_str(editor.text).is_equal(String.num(1.234567891, step_decimals(default_step)))
	editor.text = "2.718281828"
	assert_that(NumberCellType.read_editor_value(editor, column)).is_equal(
		snappedf(2.718281828, default_step),
	)


func test_boolean_sort_key() -> void:
	assert_that(BooleanCellType.get_sort_key(true, _column(TYPE_BOOL))).is_equal(1)
	assert_that(BooleanCellType.get_sort_key(false, _column(TYPE_BOOL))).is_equal(0)


func test_boolean_toggles_on_ui_accept() -> void:
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	var result := BooleanCellType.handle_input(
		accept,
		Rect2(0, 0, 100, 30),
		false,
		_column(TYPE_BOOL),
		CellStyle.new(),
		{ },
	)
	assert_dict(result).is_equal({ &"value": true, &"commit": true })


func test_boolean_ignores_other_input() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	var result := BooleanCellType.handle_input(
		key,
		Rect2(0, 0, 100, 30),
		false,
		_column(TYPE_BOOL),
		CellStyle.new(),
		{ },
	)
	assert_dict(result).is_empty()

#endregion


#region Vectors

func test_vector_sort_key_lists_the_components() -> void:
	assert_that(VectorCellType.get_sort_key(Vector3i(1, 2, 3), _column(TYPE_VECTOR3I))).is_equal(
		[1, 2, 3],
	)


func test_vector_editor_rounds_components_to_the_hint_step() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var rect := Rect2(0, 0, 240, 30)
	var on_finished := func(_save: bool) -> void:
		pass

	var column := _column(TYPE_VECTOR3, PROPERTY_HINT_RANGE, "-100,100,0.01")
	var editor := VectorCellType.create_editor(
		parent,
		rect,
		Vector3(4.2, 3, 12.3456),
		column,
		on_finished,
	)
	var texts: Array[String] = []
	for line_edit: LineEdit in editor.get_children():
		texts.append(line_edit.text)
	assert_array(texts).is_equal(["4.2", "3.0", "12.35"])
	(editor.get_child(0) as LineEdit).text = "1.006"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Vector3(1.01, 3, 12.35))


func test_int_vector_editor_rounds_decimal_input_like_the_inspector() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var on_finished := func(_save: bool) -> void:
		pass

	var column := _column(TYPE_VECTOR3I)
	var editor := VectorCellType.create_editor(
		parent,
		Rect2(0, 0, 240, 30),
		Vector3i(1, 2, 3),
		column,
		on_finished,
	)
	(editor.get_child(0) as LineEdit).text = "4.5"
	(editor.get_child(1) as LineEdit).text = "2.7"
	(editor.get_child(2) as LineEdit).text = "-4.5"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Vector3i(5, 3, -4))


@warning_ignore("unused_parameter")
func test_vector_editor_hides_float_noise_without_a_hint(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var rect := Rect2(0, 0, 240, 30)
	var on_finished := func(_save: bool) -> void:
		pass

	var editor := VectorCellType.create_editor(
		parent,
		rect,
		Vector2(4.2, -0.3),
		_column(TYPE_VECTOR2),
		on_finished,
	)
	assert_str((editor.get_child(0) as LineEdit).text).is_equal("4.2")
	assert_str((editor.get_child(1) as LineEdit).text).is_equal("-0.3")


func test_vector_editor_commits_as_soon_as_the_focus_leaves_it() -> void:
	var parent: Control = auto_free(Control.new())
	parent.focus_mode = Control.FOCUS_ALL
	add_child(parent)
	var saves: Array[bool] = []
	var on_finished := func(save: bool) -> void:
		saves.append(save)

	var editor := VectorCellType.create_editor(
		parent,
		Rect2(0, 0, 240, 30),
		Vector2i(1, 2),
		_column(TYPE_VECTOR2I),
		on_finished,
	)
	(editor.get_child(1) as LineEdit).grab_focus()
	assert_array(saves).is_empty()
	# Synchronously: DataTable discards the edit when the click that took the focus reaches it.
	parent.grab_focus()
	assert_array(saves).is_equal([true])


func test_vector_editor_snaps_components_like_the_inspector() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var on_finished := func(_save: bool) -> void:
		pass

	var column := _column(TYPE_VECTOR2I, PROPERTY_HINT_RANGE, "1,10,2")
	var editor := VectorCellType.create_editor(
		parent,
		Rect2(0, 0, 240, 30),
		Vector2i(1, 1),
		column,
		on_finished,
	)
	(editor.get_child(0) as LineEdit).text = "4"
	(editor.get_child(1) as LineEdit).text = "20"
	# Unlike a number, a component can go past the range: the inspector only takes its step.
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Vector2i(5, 21))


func test_vector_editor_keeps_components_that_do_not_parse() -> void:
	var parent: Control = auto_free(Control.new())
	add_child(parent)
	var rect := Rect2(0, 0, 240, 30)
	var on_finished := func(_save: bool) -> void:
		pass

	var column := _column(TYPE_VECTOR3I)
	var editor := VectorCellType.create_editor(parent, rect, Vector3i(1, 2, 3), column, on_finished)
	(editor.get_child(1) as LineEdit).text = "7"
	(editor.get_child(2) as LineEdit).text = "abc"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Vector3i(1, 7, 3))

	column = _column(TYPE_VECTOR2, PROPERTY_HINT_RANGE, "0,1,0.001")
	editor = VectorCellType.create_editor(parent, rect, null, column, on_finished)
	(editor.get_child(0) as LineEdit).text = "0.5"
	(editor.get_child(1) as LineEdit).text = "abc"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Vector2(0.5, 0))


func test_math_types_list_their_components_like_the_inspector() -> void:
	assert_array(MathCellType.get_labels(_column(TYPE_RECT2I))).is_equal(["x", "y", "w", "h"])
	assert_array(MathCellType.get_labels(_column(TYPE_PLANE))).is_equal(["x", "y", "z", "d"])
	assert_array(VectorCellType.get_sort_key(Rect2i(1, 2, 3, 4), _column(TYPE_RECT2I))) \
			.is_equal([1, 2, 3, 4])
	assert_array(VectorCellType.get_sort_key(Plane(0, 1, 0, 2.5), _column(TYPE_PLANE))) \
			.is_equal([0.0, 1.0, 0.0, 2.5])
	assert_array(MathCellType.get_components(null, _column(TYPE_QUATERNION))).is_empty()


func test_plane_suffix_only_follows_the_distance() -> void:
	var column := _column(TYPE_PLANE, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(MathCellType.get_component_suffix(column, 0)).is_empty()
	assert_str(MathCellType.get_component_suffix(column, 3)).is_equal(" m")
	column = _column(TYPE_RECT2, PROPERTY_HINT_NONE, "suffix:px")
	assert_str(MathCellType.get_component_suffix(column, 0)).is_equal(" px")


func test_rect_editor_edits_position_and_size() -> void:
	var column := _column(TYPE_RECT2, PROPERTY_HINT_RANGE, "0,100,0.5")
	var editor := _vector_editor(Rect2(1, 2, 3, 4), column)
	assert_array(_field_texts(editor)).is_equal(["1.0", "2.0", "3.0", "4.0"])
	(editor.get_child(2) as LineEdit).text = "7.3"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Rect2(1, 2, 7.5, 4))


func test_int_rect_editor_rounds_decimal_input_like_the_inspector() -> void:
	var column := _column(TYPE_RECT2I)
	var editor := _vector_editor(Rect2i(1, 2, 3, 4), column)
	assert_array(_field_texts(editor)).is_equal(["1", "2", "3", "4"])
	(editor.get_child(3) as LineEdit).text = "5.6"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Rect2i(1, 2, 3, 6))


func test_plane_and_quaternion_editors_edit_their_four_numbers() -> void:
	var column := _column(TYPE_PLANE, PROPERTY_HINT_RANGE, "-10,10,0.01")
	var editor := _vector_editor(Plane(0, 1, 0, 2.5), column)
	assert_array(_field_texts(editor)).is_equal(["0.0", "1.0", "0.0", "2.5"])
	(editor.get_child(3) as LineEdit).text = "-1"
	assert_that(VectorCellType.read_editor_value(editor, column)).is_equal(Plane(0, 1, 0, -1))

	column = _column(TYPE_QUATERNION, PROPERTY_HINT_RANGE, "-1,1,0.001")
	editor = _vector_editor(null, column)
	assert_array(_field_texts(editor)).is_equal(["0.0", "0.0", "0.0", "1.0"])
	(editor.get_child(1) as LineEdit).text = "0.5"
	assert_that(VectorCellType.read_editor_value(editor, column)) \
			.is_equal(Quaternion(0, 0.5, 0, 1))


func test_matrices_have_one_component_per_column_vector() -> void:
	var column := _column(TYPE_TRANSFORM2D)
	var transform := Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6))
	assert_array(MathCellType.get_labels(column)).is_equal(["x", "y", "o"])
	assert_array(MathCellType.get_components(transform, column)) \
			.is_equal([Vector2(1, 2), Vector2(3, 4), Vector2(5, 6)])
	column = _column(TYPE_TRANSFORM3D)
	var transform_3d := Transform3D(Basis.IDENTITY, Vector3(7, 8, 9))
	assert_array(MathCellType.get_labels(column)).is_equal(["x", "y", "z", "o"])
	assert_array(MathCellType.get_components(transform_3d, column)) \
			.is_equal([Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(7, 8, 9)])
	assert_array(MathCellType.get_labels(_column(TYPE_PROJECTION))).is_equal(["x", "y", "z", "w"])
	assert_array(MathCellType.get_sort_key(Basis.IDENTITY, _column(TYPE_BASIS))) \
			.is_equal([Vector3.RIGHT, Vector3.UP, Vector3.BACK])


func test_aabb_lists_its_six_numbers_like_the_inspector() -> void:
	var column := _column(TYPE_AABB)
	var aabb := AABB(Vector3(1, 2, 3), Vector3(4, 5, 6))
	assert_array(MathCellType.get_labels(column)).is_equal(["x", "y", "z", "w", "h", "d"])
	assert_array(MathCellType.get_components(aabb, column)).is_equal([1.0, 2.0, 3.0, 4.0, 5.0, 6.0])


func test_aabb_editor_edits_position_and_size() -> void:
	var column := _column(TYPE_AABB, PROPERTY_HINT_RANGE, "-100,100,0.5")
	var editor := _vector_editor(AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)), column)
	assert_array(_field_texts(editor)).is_equal(["1.0", "2.0", "3.0", "4.0", "5.0", "6.0"])
	(editor.get_child(4) as LineEdit).text = "7.3"
	assert_that(VectorCellType.read_editor_value(editor, column)) \
			.is_equal(AABB(Vector3(1, 2, 3), Vector3(4, 7.5, 6)))


func test_matrix_component_shows_the_numbers_of_its_vector() -> void:
	var column := _column(TYPE_BASIS, PROPERTY_HINT_RANGE, "-1,1,0.001")
	assert_str(MathCellType.format_component(Vector3(1, 0.70710678, 0), column)) \
			.is_equal("1.0, 0.707, 0.0")
	assert_str(MathCellType.format_component(0.70710678, column)).is_equal("0.707")


func test_transform_suffix_only_follows_the_origin() -> void:
	var column := _column(TYPE_TRANSFORM3D, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(MathCellType.get_component_suffix(column, 2)).is_empty()
	assert_str(MathCellType.get_component_suffix(column, 3)).is_equal(" m")
	# The inspector puts it after the w of each column vector: one per slot here.
	column = _column(TYPE_PROJECTION, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(MathCellType.get_component_suffix(column, 0)).is_equal(" m")


func test_matrix_tooltip_shows_every_component_in_full() -> void:
	var transform := Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6))
	assert_str(MathCellType.get_tooltip(transform, _column(TYPE_TRANSFORM2D))) \
			.is_equal("x: (1.0, 2.0)\ny: (3.0, 4.0)\no: (5.0, 6.0)")
	# Editable types fit in their cell: their tooltip stays the value as code.
	assert_str(VectorCellType.get_tooltip(Rect2(1, 2, 3, 4), _column(TYPE_RECT2))) \
			.is_equal("Rect2(1, 2, 3, 4)")

#endregion


#region Color

func test_color_sort_key_orders_by_hue() -> void:
	var column := _column(TYPE_COLOR)
	assert_array(ColorCellType.get_sort_key(Color.RED, column)).is_equal([0.0, 1.0, 1.0, 1.0])
	var red_key: Array = ColorCellType.get_sort_key(Color.RED, column)
	var blue_key: Array = ColorCellType.get_sort_key(Color.BLUE, column)
	assert_float(red_key[0]).is_less(blue_key[0])


func test_color_tooltip() -> void:
	assert_str(ColorCellType.get_tooltip(Color(1, 0.5, 0, 1), _column(TYPE_COLOR))).is_equal(
		"R: 1.00\nG: 0.50\nB: 0.00\nA: 1.00\n",
	)


func test_color_no_alpha_tooltip_leaves_out_alpha() -> void:
	var column := _column(TYPE_COLOR, PROPERTY_HINT_COLOR_NO_ALPHA)
	assert_str(ColorCellType.get_tooltip(Color(1, 0.5, 0, 0.25), column)).is_equal(
		"R: 1.00\nG: 0.50\nB: 0.00\n",
	)


@warning_ignore("unused_parameter")
func test_color_editor_opens_the_inspector_picker(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column := _column(TYPE_COLOR)
	var editor := _color_editor(Color(1, 0.5, 0, 0.25), column, [])
	var picker := editor.button.get_picker()
	assert_bool(editor.button.get_popup().visible).is_true()
	assert_bool(picker.edit_alpha).is_true()
	var settings := EditorInterface.get_editor_settings()
	var default_mode: int = settings.get_setting("interface/inspector/default_color_picker_mode")
	var default_shape: int = settings.get_setting("interface/inspector/default_color_picker_shape")
	assert_int(picker.color_mode) \
			.is_equal(settings.get_project_metadata("color_picker", "color_mode", default_mode))
	assert_int(picker.picker_shape) \
			.is_equal(settings.get_project_metadata("color_picker", "picker_shape", default_shape))
	assert_that(ColorCellType.read_editor_value(editor, column)).is_equal(Color(1, 0.5, 0, 0.25))


@warning_ignore("unused_parameter")
func test_color_no_alpha_editor_hides_alpha(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column := _column(TYPE_COLOR, PROPERTY_HINT_COLOR_NO_ALPHA)
	var editor := _color_editor(Color(1, 0.5, 0, 0.25), column, [])
	assert_bool(editor.button.get_picker().edit_alpha).is_false()
	# The stored alpha survives an edit that leaves it alone, as in the inspector.
	assert_that(ColorCellType.read_editor_value(editor, column)).is_equal(Color(1, 0.5, 0, 0.25))


@warning_ignore("unused_parameter")
func test_color_editor_previews_the_picked_color_without_saving_it(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var saves: Array[bool] = []
	var editor := _color_editor(Color.RED, _column(TYPE_COLOR), saves)
	var previews: Array[Color] = []
	ColorCellType.get_preview_signal(editor).connect(
		func(color: Color) -> void:
			previews.append(color),
	)
	_pick_color(editor, Color.BLUE)
	assert_array(previews).is_equal([Color.BLUE])
	assert_array(saves).is_empty()


@warning_ignore("unused_parameter")
func test_color_editor_saves_the_color_picked_before_clicking_away(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var saves: Array[bool] = []
	var editor := _color_editor(Color.RED, _column(TYPE_COLOR), saves)
	_pick_color(editor, Color.BLUE)
	editor.button.get_popup().hide()
	assert_array(saves).is_equal([true])
	assert_that(ColorCellType.read_editor_value(editor, _column(TYPE_COLOR))).is_equal(Color.BLUE)


@warning_ignore("unused_parameter")
func test_color_editor_saves_nothing_on_escape(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var saves: Array[bool] = []
	var editor := _color_editor(Color.RED, _column(TYPE_COLOR), saves)
	_pick_color(editor, Color.BLUE)
	Input.action_press(&"ui_cancel")
	editor.button.get_popup().hide()
	Input.action_release(&"ui_cancel")
	assert_array(saves).is_equal([false])
	assert_that(ColorCellType.read_editor_value(editor, _column(TYPE_COLOR))).is_equal(Color.RED)


@warning_ignore("unused_parameter")
func test_color_editor_freed_by_the_table_ends_no_edit(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var saves: Array[bool] = []
	var editor := _color_editor(Color.RED, _column(TYPE_COLOR), saves)
	_pick_color(editor, Color.BLUE)
	# The table frees the editor when an edit ends some other way, as when it scrolls.
	editor.queue_free()
	await get_tree().process_frame
	assert_array(saves).is_empty()

#endregion


#region Enum and bit flags

func test_parse_enum_hint_string() -> void:
	assert_dict(EnumCellType.parse_enum_hint_string("A,B,C")).is_equal({ 0: "A", 1: "B", 2: "C" })
	assert_dict(EnumCellType.parse_enum_hint_string("A,B:4,C")).is_equal({ 0: "A", 4: "B", 5: "C" })
	assert_dict(EnumCellType.parse_enum_hint_string("Low:-1,High")) \
			.is_equal({ -1: "Low", 0: "High" })
	assert_dict(EnumCellType.parse_enum_hint_string("")).is_empty()


func test_numeric_enum_choices() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_ENUM, "Low,High:5")
	assert_dict(EnumCellType._get_choices(column)).is_equal({ 0: "Low", 5: "High" })
	assert_that(EnumCellType.get_sort_key(5, column)).is_equal(5.0)


func test_string_enum_choices() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_ENUM, "red,green")
	assert_dict(EnumCellType._get_choices(column)).is_equal({ "red": "red", "green": "green" })
	assert_that(EnumCellType.get_sort_key("red", column)).is_equal("red")


func test_input_actions_list_project_actions_before_builtin_ones() -> void:
	const SETTING := "input/yard_test_action"
	ProjectSettings.set_setting(SETTING, { "deadzone": 0.2, "events": [] })
	ProjectSettings.set_setting(SETTING + ".macos", { "deadzone": 0.2, "events": [] })

	var actions := InputNameCellType.get_input_actions(false)
	var actions_with_builtin := InputNameCellType.get_input_actions(true)

	ProjectSettings.set_setting(SETTING, null)
	ProjectSettings.set_setting(SETTING + ".macos", null)
	assert_array(actions).contains(["yard_test_action"]).not_contains(["ui_accept"])
	assert_array(actions).not_contains(["yard_test_action.macos"])
	assert_array(actions_with_builtin).contains(["yard_test_action", "ui_accept"])
	assert_int(actions_with_builtin.find("yard_test_action")) \
			.is_less(actions_with_builtin.find("ui_accept"))


func test_bit_flags_implicit_values_follow_item_position() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "A,B,C:8")
	assert_dict(BitFlagsCellType._get_flags(column)).is_equal({ 1: "A", 2: "B", 8: "C" })


func test_bit_flags_filter_key_lists_the_set_flags() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "Fire,Water,Earth")
	assert_that(BitFlagsCellType.get_filter_key(5, column)).is_equal("Fire Earth")
	assert_that(BitFlagsCellType.get_filter_key(0, column)).is_equal("")
	assert_that(BitFlagsCellType.get_sort_key(5, column)).is_equal("5")


func test_bit_flags_composite_flag_needs_all_its_bits() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "A:1,B:2,AB:3,C:4")
	assert_that(BitFlagsCellType.get_filter_key(1, column)).is_equal("A")
	assert_that(BitFlagsCellType.get_filter_key(3, column)).is_equal("A B AB")
	assert_that(BitFlagsCellType.get_filter_key(6, column)).is_equal("B C")


func test_bit_flags_zero_flag_is_never_set() -> void:
	var column := _column(TYPE_INT, PROPERTY_HINT_FLAGS, "NONE:0,A:1")
	assert_that(BitFlagsCellType.get_filter_key(0, column)).is_equal("")
	assert_that(BitFlagsCellType.get_filter_key(1, column)).is_equal("A")


func test_layers_go_by_their_project_settings_names() -> void:
	const SETTING := "layer_names/2d_physics/layer_%d"
	var previous_names: Array[String] = [
		ProjectSettings.get_setting(SETTING % 1),
		ProjectSettings.get_setting(SETTING % 3),
	]
	ProjectSettings.set_setting(SETTING % 1, "World")
	ProjectSettings.set_setting(SETTING % 3, "Enemies")
	# The column caches its flags: they keep the names after the settings are restored.
	var column := _column(TYPE_INT, PROPERTY_HINT_LAYERS_2D_PHYSICS)
	var flags := BitFlagsCellType._get_flags(column)
	ProjectSettings.set_setting(SETTING % 1, previous_names[0])
	ProjectSettings.set_setting(SETTING % 3, previous_names[1])

	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1]).is_equal("World")
	assert_str(flags[1 << 2]).is_equal("Enemies")
	assert_that(BitFlagsCellType.get_filter_key(0b101, column)).is_equal("World Enemies")


func test_layers_without_a_name_go_by_their_number() -> void:
	var flags := BitFlagsCellType._get_flags(_column(TYPE_INT, PROPERTY_HINT_LAYERS_AVOIDANCE))
	assert_int(flags.size()).is_equal(32)
	assert_str(flags[1 << 31]).is_equal(CellType.editor_tr("Layer %d") % 32)


func test_render_layers_stop_at_twenty() -> void:
	var flags := BitFlagsCellType._get_flags(_column(TYPE_INT, PROPERTY_HINT_LAYERS_3D_RENDER))
	assert_array(flags.keys()).has_size(20).contains([1 << 19]).not_contains([1 << 20])

#endregion


#region Collections

func test_array_text() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(CollectionCellType.get_sort_key([1, "a", null], column)).is_equal('[1, "a", null]')
	assert_that(CollectionCellType.get_filter_key([], column)).is_equal("[]")


func test_nested_collections_show_their_size() -> void:
	var column := _column(TYPE_ARRAY)
	assert_that(CollectionCellType.get_sort_key([[1, 2], { "a": 1 }], column)).is_equal(
		"[Array(2), Dict(1)]",
	)


func test_enum_array_shows_labels() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High")
	assert_that(CollectionCellType.get_sort_key([0, 1, 7], column)).is_equal("[Low, High, ?:7]")


func test_dictionary_text() -> void:
	var column := _column(TYPE_DICTIONARY)
	assert_that(CollectionCellType.get_sort_key({ &"potion": 3 }, column)).is_equal(
		'{ &"potion": 3 }',
	)


func test_dictionary_with_enum_keys_shows_labels() -> void:
	var column := _column(TYPE_DICTIONARY, PROPERTY_HINT_TYPE_STRING, "2/2:Low,High;4:")
	assert_that(CollectionCellType.get_sort_key({ 1: "x" }, column)).is_equal('{ High: "x" }')


func test_resource_array_shows_labels_and_empty_slots() -> void:
	var column := _column(TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "24/17:Resource")
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(CollectionCellType.get_sort_key([potion, null], column)).is_equal(
		"[<potion.tres>, <empty>]",
	)


func test_collection_tooltip_is_indented() -> void:
	var column := _column(TYPE_ARRAY)
	assert_str(CollectionCellType.get_tooltip([1, [2]], column)).is_equal(
		"[\n    1,\n    [\n        2\n    ]\n]",
	)

#endregion


#region Paths

func test_file_filters_come_from_the_hint_string() -> void:
	var column := _column(TYPE_STRING, PROPERTY_HINT_FILE, "*.png, *.webp ; WebP Images,")
	assert_array(PathCellType.get_file_filters(column)) \
			.contains_exactly(["*.png", "*.webp ; WebP Images"])
	var unfiltered_column := _column(TYPE_STRING, PROPERTY_HINT_FILE)
	assert_array(PathCellType.get_file_filters(unfiltered_column)).is_empty()

#endregion


#region Resources and registry entries

func test_resource_label_falls_back_to_the_file_name() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_str(ResourceCellType.get_label(potion)).is_equal("potion.tres")
	var named := Gradient.new()
	named.resource_name = "Sunset"
	assert_str(ResourceCellType.get_label(named)).is_equal("Sunset")
	assert_str(ResourceCellType.get_label(Gradient.new())).is_equal("Gradient")


func test_resource_keys() -> void:
	var column := _column(TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Resource")
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(ResourceCellType.get_sort_key(potion, column)).is_equal("potion.tres")
	assert_that(ResourceCellType.get_filter_key(null, column)).is_equal("<empty>")


func test_registry_entry_choices_follow_the_sort_option() -> void:
	var custom_hint := RegistryIO.CustomHint.parse("%s,sort=-price" % Fixtures.SHOP_REGISTRY_PATH)
	assert_array(RegistryEntryCellType._get_registry_choices(custom_hint).keys()).is_equal(
		["elixir", "sword", "potion"],
	)


func test_registry_entry_tooltip_names_the_registry() -> void:
	var column := _column(TYPE_STRING_NAME, REGISTRY_HINT, Fixtures.SHOP_REGISTRY_PATH)
	assert_str(RegistryEntryCellType.get_tooltip(&"potion", column)).is_equal(
		'Registry: shop.tres\n&"potion"',
	)

#endregion
