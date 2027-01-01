# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Vector and matrix columns: components, labels, suffixes, and the editor with one field per
## component.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const MathColumn := Namespace.MathColumn
const VectorColumn := Namespace.VectorColumn

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _table: DataTable


func _math_column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> MathColumn:
	return _set_hint(MathColumn.new(&"column", "", type), hint, hint_string)


func _vector_column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> VectorColumn:
	return _set_hint(VectorColumn.new(&"column", "", type), hint, hint_string)


func _set_hint(column: PropertyColumn, hint: PropertyHint, hint_string: String) -> PropertyColumn:
	column.property_hint = hint
	column.hint_string = hint_string
	return column


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor.
func _edit(column: PropertyColumn, value: Variant) -> HBoxContainer:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })
	_table.edit_cell(&"row", column.id)
	return _table._editor


func _field_texts(editor: HBoxContainer) -> Array[String]:
	var texts: Array[String] = []
	for line_edit: LineEdit in editor.get_children():
		texts.append(line_edit.text)
	return texts


func _field(editor: HBoxContainer, index: int) -> LineEdit:
	return editor.get_child(index)


#region Math types

func test_vector_sort_key_lists_the_components() -> void:
	assert_that(_vector_column(TYPE_VECTOR3I)._get_sort_key(Vector3i(1, 2, 3))).is_equal(
		[1, 2, 3],
	)


func test_math_types_list_their_components_like_the_inspector() -> void:
	assert_array(_vector_column(TYPE_RECT2I).get_labels()).is_equal(["x", "y", "w", "h"])
	assert_array(_vector_column(TYPE_PLANE).get_labels()).is_equal(["x", "y", "z", "d"])
	assert_array(_vector_column(TYPE_RECT2I)._get_sort_key(Rect2i(1, 2, 3, 4))) \
			.is_equal([1, 2, 3, 4])
	assert_array(_vector_column(TYPE_PLANE)._get_sort_key(Plane(0, 1, 0, 2.5))) \
			.is_equal([0.0, 1.0, 0.0, 2.5])
	assert_array(_vector_column(TYPE_QUATERNION).get_components(null)).is_empty()


func test_plane_suffix_only_follows_the_distance() -> void:
	var column: MathColumn = _vector_column(TYPE_PLANE, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(column.get_component_suffix(0)).is_empty()
	assert_str(column.get_component_suffix(3)).is_equal(" m")
	column = _vector_column(TYPE_RECT2, PROPERTY_HINT_NONE, "suffix:px")
	assert_str(column.get_component_suffix(0)).is_equal(" px")


func test_matrices_have_one_component_per_column_vector() -> void:
	var column := _math_column(TYPE_TRANSFORM2D)
	var transform := Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6))
	assert_array(column.get_labels()).is_equal(["x", "y", "o"])
	assert_array(column.get_components(transform)) \
			.is_equal([Vector2(1, 2), Vector2(3, 4), Vector2(5, 6)])
	column = _math_column(TYPE_TRANSFORM3D)
	var transform_3d := Transform3D(Basis.IDENTITY, Vector3(7, 8, 9))
	assert_array(column.get_labels()).is_equal(["x", "y", "z", "o"])
	assert_array(column.get_components(transform_3d)) \
			.is_equal([Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(7, 8, 9)])
	assert_array(_math_column(TYPE_PROJECTION).get_labels()).is_equal(["x", "y", "z", "w"])
	assert_array(_math_column(TYPE_BASIS)._get_sort_key(Basis.IDENTITY)) \
			.is_equal([Vector3.RIGHT, Vector3.UP, Vector3.BACK])


func test_aabb_lists_its_six_numbers_like_the_inspector() -> void:
	var column := _vector_column(TYPE_AABB)
	var aabb := AABB(Vector3(1, 2, 3), Vector3(4, 5, 6))
	assert_array(column.get_labels()).is_equal(["x", "y", "z", "w", "h", "d"])
	assert_array(column.get_components(aabb)).is_equal([1.0, 2.0, 3.0, 4.0, 5.0, 6.0])


func test_matrix_component_shows_the_numbers_of_its_vector() -> void:
	var column := _math_column(TYPE_BASIS, PROPERTY_HINT_RANGE, "-1,1,0.001")
	assert_str(column.format_component(Vector3(1, 0.70710678, 0))).is_equal("1.0, 0.707, 0.0")
	assert_str(column.format_component(0.70710678)).is_equal("0.707")


func test_transform_suffix_only_follows_the_origin() -> void:
	var column := _math_column(TYPE_TRANSFORM3D, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(column.get_component_suffix(2)).is_empty()
	assert_str(column.get_component_suffix(3)).is_equal(" m")
	# The inspector puts it after the w of each column vector: one per slot here.
	column = _math_column(TYPE_PROJECTION, PROPERTY_HINT_NONE, "suffix:m")
	assert_str(column.get_component_suffix(0)).is_equal(" m")


func test_matrix_tooltip_shows_every_component_in_full() -> void:
	var transform := Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6))
	assert_str(_math_column(TYPE_TRANSFORM2D)._get_tooltip(&"row", transform)) \
			.is_equal("x: (1.0, 2.0)\ny: (3.0, 4.0)\no: (5.0, 6.0)")
	# Editable types fit in their cell: their tooltip stays the value as code.
	assert_str(_vector_column(TYPE_RECT2)._get_tooltip(&"row", Rect2(1, 2, 3, 4))) \
			.is_equal("Rect2(1, 2, 3, 4)")


func test_only_vector_like_types_have_an_editor() -> void:
	assert_bool(_vector_column(TYPE_VECTOR2).has_editor()).is_true()
	assert_bool(_math_column(TYPE_BASIS).has_editor()).is_false()

#endregion


#region Editor

func test_vector_editor_rounds_the_edited_components_to_the_hint_step() -> void:
	var column := _vector_column(TYPE_VECTOR3, PROPERTY_HINT_RANGE, "-100,100,0.01")
	var editor := _edit(column, Vector3(4.2, 3, 12.3456))
	assert_array(_field_texts(editor)).is_equal(["4.2", "3.0", "12.35"])
	_field(editor, 0).text = "1.006"
	# The others keep the decimals that their text hides.
	assert_that(column.read_editor_value(editor)).is_equal(Vector3(1.01, 3, 12.3456))


func test_int_vector_editor_rounds_decimal_input_like_the_inspector() -> void:
	var column := _vector_column(TYPE_VECTOR3I)
	var editor := _edit(column, Vector3i(1, 2, 3))
	_field(editor, 0).text = "4.5"
	_field(editor, 1).text = "2.7"
	_field(editor, 2).text = "-4.5"
	assert_that(column.read_editor_value(editor)).is_equal(Vector3i(5, 3, -4))


@warning_ignore("unused_parameter")
func test_vector_editor_hides_float_noise_without_a_hint(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_vector_column(TYPE_VECTOR2), Vector2(4.2, -0.3))
	assert_array(_field_texts(editor)).is_equal(["4.2", "-0.3"])


func test_vector_editor_opens_over_the_cell_and_focuses_the_first_field() -> void:
	var column := _vector_column(TYPE_VECTOR2I)
	var editor := _edit(column, Vector2i(1, 2))
	var rect := _table.get_cell_rect(&"row", column.id)
	assert_vector(editor.position).is_equal(rect.position)
	# The fields can need more room than the cell, as in the inspector's theme.
	assert_float(editor.size.x).is_greater_equal(rect.size.x)
	assert_bool(_field(editor, 0).has_focus()).is_true()


func test_vector_editor_commits_when_a_field_is_submitted() -> void:
	var column := _vector_column(TYPE_VECTOR2I)
	var editor := _edit(column, Vector2i(1, 2))
	_field(editor, 1).text = "7"
	_field(editor, 1).text_submitted.emit("7")
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", column.id)).is_equal(Vector2i(1, 7))


func test_vector_editor_commits_as_soon_as_the_focus_leaves_it() -> void:
	var other_control: Control = auto_free(Control.new())
	other_control.focus_mode = Control.FOCUS_ALL
	add_child(other_control)
	var column := _vector_column(TYPE_VECTOR2I)
	var editor := _edit(column, Vector2i(1, 2))
	_field(editor, 0).text = "5"
	_field(editor, 1).grab_focus()
	assert_bool(_table.is_editing()).is_true()
	# Synchronously: the table discards the edit when the click that took the focus reaches it.
	other_control.grab_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_bool(other_control.has_focus()).is_true()
	assert_that(_table.get_cell_value(&"row", column.id)).is_equal(Vector2i(5, 2))


func test_leaving_the_vector_editor_unchanged_keeps_the_decimals_it_hides() -> void:
	var column := _vector_column(TYPE_VECTOR2, PROPERTY_HINT_RANGE, "0,10,0.01")
	var editor := _edit(column, Vector2(1.23456, 2.0))
	assert_array(_field_texts(editor)).is_equal(["1.23", "2.0"])
	_table.grab_focus()
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"row", column.id)).is_equal(Vector2(1.23456, 2.0))


func test_escape_cancels_the_vector_editor() -> void:
	var column := _vector_column(TYPE_VECTOR2I)
	var editor := _edit(column, Vector2i(1, 2))
	_field(editor, 0).text = "5"
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	assert_bool(_table.is_editing()).is_false()
	assert_bool(_table.has_focus()).is_true()
	assert_that(_table.get_cell_value(&"row", column.id)).is_equal(Vector2i(1, 2))


func test_vector_editor_snaps_components_like_the_inspector() -> void:
	var column := _vector_column(TYPE_VECTOR2I, PROPERTY_HINT_RANGE, "1,10,2")
	var editor := _edit(column, Vector2i(1, 1))
	_field(editor, 0).text = "4"
	_field(editor, 1).text = "20"
	# Unlike a number, a component can go past the range: the inspector only takes its step.
	assert_that(column.read_editor_value(editor)).is_equal(Vector2i(5, 21))


func test_vector_editor_keeps_components_that_do_not_parse() -> void:
	var column := _vector_column(TYPE_VECTOR3I)
	var editor := _edit(column, Vector3i(1, 2, 3))
	_field(editor, 1).text = "7"
	_field(editor, 2).text = "abc"
	assert_that(column.read_editor_value(editor)).is_equal(Vector3i(1, 7, 3))

	column = _vector_column(TYPE_VECTOR2, PROPERTY_HINT_RANGE, "0,1,0.001")
	editor = _edit(column, null)
	_field(editor, 0).text = "0.5"
	_field(editor, 1).text = "abc"
	assert_that(column.read_editor_value(editor)).is_equal(Vector2(0.5, 0))


func test_rect_editor_edits_position_and_size() -> void:
	var column := _vector_column(TYPE_RECT2, PROPERTY_HINT_RANGE, "0,100,0.5")
	var editor := _edit(column, Rect2(1, 2, 3, 4))
	assert_array(_field_texts(editor)).is_equal(["1.0", "2.0", "3.0", "4.0"])
	_field(editor, 2).text = "7.3"
	assert_that(column.read_editor_value(editor)).is_equal(Rect2(1, 2, 7.5, 4))


func test_int_rect_editor_rounds_decimal_input_like_the_inspector() -> void:
	var column := _vector_column(TYPE_RECT2I)
	var editor := _edit(column, Rect2i(1, 2, 3, 4))
	assert_array(_field_texts(editor)).is_equal(["1", "2", "3", "4"])
	_field(editor, 3).text = "5.6"
	assert_that(column.read_editor_value(editor)).is_equal(Rect2i(1, 2, 3, 6))


func test_plane_and_quaternion_editors_edit_their_four_numbers() -> void:
	var column := _vector_column(TYPE_PLANE, PROPERTY_HINT_RANGE, "-10,10,0.01")
	var editor := _edit(column, Plane(0, 1, 0, 2.5))
	assert_array(_field_texts(editor)).is_equal(["0.0", "1.0", "0.0", "2.5"])
	_field(editor, 3).text = "-1"
	assert_that(column.read_editor_value(editor)).is_equal(Plane(0, 1, 0, -1))

	column = _vector_column(TYPE_QUATERNION, PROPERTY_HINT_RANGE, "-1,1,0.001")
	editor = _edit(column, null)
	assert_array(_field_texts(editor)).is_equal(["0.0", "0.0", "0.0", "1.0"])
	_field(editor, 1).text = "0.5"
	assert_that(column.read_editor_value(editor)).is_equal(Quaternion(0, 0.5, 0, 1))


func test_aabb_editor_edits_position_and_size() -> void:
	var column := _vector_column(TYPE_AABB, PROPERTY_HINT_RANGE, "-100,100,0.5")
	var editor := _edit(column, AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)))
	assert_array(_field_texts(editor)).is_equal(["1.0", "2.0", "3.0", "4.0", "5.0", "6.0"])
	_field(editor, 4).text = "7.3"
	assert_that(column.read_editor_value(editor)) \
			.is_equal(AABB(Vector3(1, 2, 3), Vector3(4, 7.5, 6)))

#endregion
