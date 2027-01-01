# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Color columns: sorting by hue, the tooltip, and the inspector's color picker as editor.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const ColorColumn := Namespace.ColorColumn

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _table: DataTable
var _edits: Array = []


func _new_column(hint: PropertyHint = PROPERTY_HINT_NONE) -> ColorColumn:
	var column := ColorColumn.new(&"column", "", TYPE_COLOR)
	column.property_hint = hint
	return column


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor. The edits are appended to [member _edits].
func _edit(column: PropertyColumn, value: Variant) -> ColorColumn.EditedColor:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })
	_edits = []
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edits.append([edit.old_value, edit.new_value])
	)
	_table.edit_cell(&"row", column.id)
	return _table._editor


## Does what the picker does when the user picks a color.
func _pick_color(editor: ColorColumn.EditedColor, color: Color) -> void:
	var picker := editor.button.get_picker()
	picker.color = color
	picker.color_changed.emit(color)


func test_sort_key_orders_by_hue() -> void:
	var column := _new_column()
	assert_array(column._get_sort_key(Color.RED)).is_equal([0.0, 1.0, 1.0, 1.0])
	var red_key: Array = column._get_sort_key(Color.RED)
	var blue_key: Array = column._get_sort_key(Color.BLUE)
	assert_float(red_key[0]).is_less(blue_key[0])


func test_tooltip() -> void:
	assert_str(_new_column()._get_tooltip(&"row", Color(1, 0.5, 0, 1))).is_equal(
		"R: 1.00\nG: 0.50\nB: 0.00\nA: 1.00\n",
	)


func test_no_alpha_tooltip_leaves_out_alpha() -> void:
	var column := _new_column(PROPERTY_HINT_COLOR_NO_ALPHA)
	assert_str(column._get_tooltip(&"row", Color(1, 0.5, 0, 0.25))).is_equal(
		"R: 1.00\nG: 0.50\nB: 0.00\n",
	)


@warning_ignore("unused_parameter")
func test_editor_opens_the_inspector_picker(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(), Color(1, 0.5, 0, 0.25))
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
	assert_that(editor.button.color).is_equal(Color(1, 0.5, 0, 0.25))


@warning_ignore("unused_parameter")
func test_editor_focuses_the_hex_field_with_its_text_selected(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var color := Color(1, 0.6, 0.2, 0.4)
	var editor := _edit(_new_column(), color)
	await get_tree().process_frame
	await get_tree().process_frame
	var field := editor.button.get_popup().gui_get_focus_owner() as LineEdit
	assert_object(field).is_not_null()
	assert_bool(Color.html(field.text).is_equal_approx(color)).is_true()
	assert_str(field.get_selected_text()).is_equal(field.text)


@warning_ignore("unused_parameter")
func test_no_alpha_editor_hides_alpha(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(PROPERTY_HINT_COLOR_NO_ALPHA), Color(1, 0.5, 0, 0.25))
	assert_bool(editor.button.get_picker().edit_alpha).is_false()
	# The stored alpha survives an edit that leaves it alone, as in the inspector.
	assert_that(editor.button.color).is_equal(Color(1, 0.5, 0, 0.25))


@warning_ignore("unused_parameter")
func test_editor_previews_the_picked_color_without_saving_it(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(), Color.RED)
	_pick_color(editor, Color.BLUE)
	assert_that(_table._edit_preview).is_equal(Color.BLUE)
	assert_bool(_table.is_editing()).is_true()
	assert_array(_edits).is_empty()


@warning_ignore("unused_parameter")
func test_editor_saves_the_color_picked_before_clicking_away(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(), Color.RED)
	_pick_color(editor, Color.BLUE)
	editor.button.get_popup().hide()
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([[Color.RED, Color.BLUE]])


@warning_ignore("unused_parameter")
func test_editor_saves_nothing_on_escape(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(), Color.RED)
	_pick_color(editor, Color.BLUE)
	Input.action_press(&"ui_cancel")
	editor.button.get_popup().hide()
	Input.action_release(&"ui_cancel")
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(Color.RED)


@warning_ignore("unused_parameter")
func test_editor_freed_by_the_table_saves_nothing(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var editor := _edit(_new_column(), Color.RED)
	_pick_color(editor, Color.BLUE)
	# The table frees the editor when an edit ends some other way, as when it scrolls.
	_table.cancel_edit()
	await get_tree().process_frame
	assert_bool(is_instance_valid(editor)).is_false()
	assert_array(_edits).is_empty()
	assert_that(_table.get_cell_value(&"row", &"column")).is_equal(Color.RED)
