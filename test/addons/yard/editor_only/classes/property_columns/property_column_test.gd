# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory


func _column(
	type: Variant.Type,
	hint: PropertyHint = PROPERTY_HINT_NONE,
	hint_string: String = "",
) -> PropertyColumn:
	return PropertyColumnFactory.create_column(
		{ &"name": &"column", &"type": type, &"hint": hint, &"hint_string": hint_string },
	)


func test_numeric_columns_are_right_aligned() -> void:
	assert_int(_column(TYPE_INT).alignment).is_equal(HORIZONTAL_ALIGNMENT_RIGHT)
	assert_int(_column(TYPE_FLOAT).alignment).is_equal(HORIZONTAL_ALIGNMENT_RIGHT)
	assert_int(_column(TYPE_STRING).alignment).is_equal(HORIZONTAL_ALIGNMENT_LEFT)
	var centered := PropertyColumn.new(&"name", "Name", TYPE_STRING, HORIZONTAL_ALIGNMENT_CENTER)
	assert_int(centered.alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)


func test_by_itself_a_column_shows_the_value_as_text() -> void:
	var column := PropertyColumn.new(&"column", "", TYPE_VECTOR2)
	assert_that(column._get_sort_key(Vector2(1, 2))).is_equal("(1.0, 2.0)")
	assert_str(column._get_filter_text(Vector2(1, 2))).is_equal("(1.0, 2.0)")
	assert_str(column._get_tooltip(&"row", Vector2(1, 2))).is_equal("Vector2(1, 2)")
	assert_bool(column.has_editor()).is_false()
	assert_object(column._create_editor(&"row", Vector2(1, 2))).is_null()


func test_get_cached_computes_once() -> void:
	var column := _column(TYPE_STRING)
	var calls: Array[int] = [0]
	var compute := func() -> int:
		calls[0] += 1
		return 42
	assert_int(column.get_cached(&"answer", compute)).is_equal(42)
	assert_int(column.get_cached(&"answer", compute)).is_equal(42)
	assert_int(calls[0]).is_equal(1)


func test_has_editor_unless_the_cells_are_only_clicked_or_dragged() -> void:
	assert_bool(_column(TYPE_INT, PROPERTY_HINT_RANGE, "0,10").has_editor()).is_true()
	assert_bool(_column(TYPE_COLOR).has_editor()).is_true()
	assert_bool(_column(TYPE_STRING).has_editor()).is_true()
	assert_bool(_column(TYPE_BOOL).has_editor()).is_false()
	# Matrices have no text editor to fall back on: the inspector edits them.
	assert_bool(_column(TYPE_TRANSFORM3D).has_editor()).is_false()


func test_send_the_mouse_release_missed_when_a_dialog_closes() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	assert_bool(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)).is_true()

	await PropertyColumn._send_missed_mouse_release()
	Input.flush_buffered_events()
	assert_bool(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)).is_false()
