# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Data, sorting, filtering and selection of the generic spreadsheet. Rendering is left out.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)

var _table: DataTable


## Sorts its cells by the length of their text, and filters them on their text reversed.
class LengthColumn extends DataTableColumn:
	func _get_sort_key(value: Variant) -> Variant:
		return str(value).length()


	func _get_filter_text(value: Variant) -> String:
		return str(value).reverse()


	func _get_tooltip(row: StringName, value: Variant) -> String:
		return "%s: %s" % [row, value]


## Sorts its cells by their rank in [member ranks], or else by their value. Counts the sort keys it
## gives.
class RankColumn extends DataTableColumn:
	var ranks: Dictionary = { }
	var sort_key_count := 0


	func _get_sort_key(value: Variant) -> Variant:
		sort_key_count += 1
		return ranks.get(value, value)


## Counts the updates of its cache.
class CacheColumn extends DataTableColumn:
	var cache_updates := 0


	func _update_cache() -> void:
		cache_updates += 1


## Edits its cells with a line edit. A press on a cell starts a drag, which previews the horizontal
## position of the mouse and commits it on release. Key presses commit "key". Records its inputs.
class EditedColumn extends DataTableColumn:
	var editor: LineEdit
	var inputs: Array[Array] = []
	var locked_row: StringName = &""
	var is_handling_input := true
	var is_committing_on_release := true


	func _is_cell_editable(row: StringName) -> bool:
		return row != locked_row


	func _cell_input(event: InputEvent, _rect: Rect2, row: StringName, value: Variant) -> bool:
		inputs.append([event.get_class(), row, value])
		if not is_handling_input:
			return false
		var mouse_button := event as InputEventMouseButton
		if event is InputEventMouseMotion:
			preview_edit(event.position.x)
		elif event is InputEventKey:
			commit_edit("key")
		elif mouse_button and not mouse_button.pressed and is_committing_on_release:
			commit_edit(value)
		return true


	func _create_editor(_row: StringName, value: Variant) -> Node:
		editor = LineEdit.new()
		editor.text = value
		editor.text_submitted.connect(commit_edit)
		return editor


## Records the rects it is drawn in.
class RecordedStyle extends StyleBox:
	var rects: Array[Rect2] = []


	func _draw(_canvas_item: RID, rect: Rect2) -> void:
		rects.append(rect)


## Edited by a control that cancels the edit when it closes.
class ClosingColumn extends DataTableColumn:
	var editor: ClosingEditor


	func _create_editor(_row: StringName, _value: Variant) -> Node:
		editor = ClosingEditor.new()
		editor.closed.connect(cancel_edit)
		return editor


## Uses its tree after it emits [signal closed], as ColorPickerButton does after popup_closed.
class ClosingEditor extends Control:
	signal closed

	var is_in_tree_once_closed := false


	func _init() -> void:
		focus_mode = FOCUS_ALL


	func close() -> void:
		closed.emit()
		is_in_tree_once_closed = is_inside_tree()


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	# Its _ready() anchors it to the full rect of its parent, which isn't a control here.
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [
		DataTableColumn.new(&"name", "Name"),
		DataTableColumn.new(&"price", "Price"),
		DataTableColumn.new(&"color", "Color"),
	]
	_table.columns = columns
	_table.set_rows(
		{
			&"potion": { &"name": "Potion", &"price": 10, &"color": Color.RED },
			&"sword": { &"name": "Sword", &"price": 30, &"color": Color.BLUE },
			&"elixir": { &"name": "Elixir", &"price": 5, &"color": Color.GREEN },
		},
	)


func test_set_rows_keeps_the_given_order() -> void:
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])
	assert_array(_table.get_rows()).is_equal([&"potion", &"sword", &"elixir"])
	assert_that(_table.get_cell_value(&"sword", &"price")).is_equal(30)


func test_get_rows_keeps_the_order_rows_were_added_in() -> void:
	_table.set_row(&"potion", { &"name": "Big Potion" })
	_table.remove_row(&"sword")
	_table.set_row(&"sword", { &"name": "Sword" })
	assert_array(_table.get_rows()).is_equal([&"potion", &"elixir", &"sword"])


func test_set_rows_copies_the_given_rows() -> void:
	var row := { &"name": "Potion", &"price": 10 }
	_table.set_rows({ &"potion": row })
	_table.set_cell_value(&"potion", &"price", 15)
	assert_that(_table.get_cell_value(&"potion", &"price")).is_equal(15)
	assert_that(row[&"price"]).is_equal(10)


func test_set_rows_takes_string_keys() -> void:
	_table.set_rows({ "shield": { "name": "Shield" } })
	assert_bool(_table.has_row(&"shield")).is_true()
	assert_that(_table.get_cell_value(&"shield", &"name")).is_equal("Shield")


func test_set_rows_applies_the_sort() -> void:
	_table.sort_column = &"price"
	_table.set_rows(
		{
			&"sword": { &"price": 30 },
			&"shield": { &"price": 40 },
			&"club": { &"price": 3 },
		},
	)
	assert_array(_table.get_displayed_rows()).is_equal([&"club", &"sword", &"shield"])
	assert_array(_table.get_rows()).is_equal([&"sword", &"shield", &"club"])


func test_clear_rows_keeps_the_columns() -> void:
	_table.clear_rows()
	assert_array(_table.get_rows()).is_empty()
	assert_array(_table.get_displayed_rows()).is_empty()
	assert_int(_table.columns.size()).is_equal(3)


func test_get_row_returns_a_copy() -> void:
	var row := _table.get_row(&"potion")
	assert_that(row).is_equal({ &"name": "Potion", &"price": 10, &"color": Color.RED })
	row[&"price"] = 99
	assert_that(_table.get_cell_value(&"potion", &"price")).is_equal(10)
	assert_that(_table.get_row(&"shield")).is_equal({ })


func test_has_cell() -> void:
	_table.set_row(&"potion", { &"name": "Potion", &"price": null })
	assert_bool(_table.has_cell(&"potion", &"price")).is_true()
	assert_bool(_table.has_cell(&"potion", &"color")).is_false()
	assert_bool(_table.has_cell(&"shield", &"name")).is_false()


func test_get_cell_value_of_an_unknown_cell_is_null() -> void:
	assert_that(_table.get_cell_value(&"shield", &"price")).is_null()
	assert_that(_table.get_cell_value(&"potion", &"weight")).is_null()


func test_sorting_by_a_numeric_column() -> void:
	_table.sort_column = &"price"
	assert_array(_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])
	_table.sort_ascending = false
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion", &"elixir"])
	assert_str(_table.sort_column).is_equal("price")
	assert_bool(_table.sort_ascending).is_false()


func test_sorting_by_a_text_column() -> void:
	_table.sort_column = &"name"
	assert_array(_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])


func test_changing_the_sort_column_sorts_again() -> void:
	_table.set_rows(
		{
			&"bow": { &"name": "Bow", &"price": 20 },
			&"axe": { &"name": "Axe", &"price": 30 },
		},
	)
	_table.sort_column = &"price"
	assert_array(_table.get_displayed_rows()).is_equal([&"bow", &"axe"])
	_table.sort_column = &"name"
	assert_array(_table.get_displayed_rows()).is_equal([&"axe", &"bow"])


func test_sorting_by_an_unknown_column_keeps_the_order() -> void:
	_table.sort_column = &"weight"
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])
	assert_str(_table.sort_column).is_equal("weight")


func test_text_is_sorted_in_natural_order_ignoring_case() -> void:
	_table.set_rows(
		{
			&"item10": { &"name": "item10" },
			&"zebra": { &"name": "Zebra" },
			&"item2": { &"name": "Item2" },
			&"apple": { &"name": "apple" },
			&"item1": { &"name": "item1" },
		},
	)
	_table.sort_column = &"name"
	assert_array(_table.get_displayed_rows()).is_equal(
		[&"apple", &"item1", &"item2", &"item10", &"zebra"],
	)


func test_rows_with_the_same_key_keep_the_order_they_were_added_in() -> void:
	# More rows than the small arrays that Godot sorts by insertion, which keeps equal keys in order.
	var rows := { }
	var even_rows: Array[StringName] = []
	var odd_rows: Array[StringName] = []
	for i in 40:
		var row := StringName("row_%d" % i)
		rows[row] = { &"price": i % 2 }
		(even_rows if i % 2 == 0 else odd_rows).append(row)
	_table.set_rows(rows)
	_table.sort_column = &"price"
	assert_array(_table.get_displayed_rows()).is_equal(even_rows + odd_rows)
	_table.sort_ascending = false
	assert_array(_table.get_displayed_rows()).is_equal(odd_rows + even_rows)


func test_sort_keys_of_different_types() -> void:
	_set_rank_column()
	_table.set_rows(
		{
			&"array_10": { &"price": [1, 10] },
			&"text": { &"price": "cheap" },
			&"int": { &"price": 3 },
			&"none": { },
			&"array_2": { &"price": [1, 2] },
			&"float": { &"price": 2.5 },
		},
	)
	_table.sort_column = &"price"
	assert_array(_table.get_displayed_rows()).is_equal(
		[&"none", &"float", &"int", &"text", &"array_2", &"array_10"],
	)
	_table.sort_ascending = false
	assert_array(_table.get_displayed_rows()).is_equal(
		[&"array_10", &"array_2", &"text", &"int", &"float", &"none"],
	)


func test_sorting_computes_each_key_once() -> void:
	var column := _set_rank_column()
	column.sort_key_count = 0
	_table.sort_column = &"price"
	assert_int(column.sort_key_count).is_equal(3)


func test_add_and_remove_columns() -> void:
	_table.set_cell_value(&"sword", &"weight", 3.5)
	var weight := DataTableColumn.new(&"weight", "Weight")
	_table.add_column(weight, 1)
	assert_array(_table.get_displayed_columns()).is_equal([&"name", &"weight", &"price", &"color"])
	assert_object(weight.get_table()).is_same(_table)
	_table.remove_column(&"weight")
	assert_array(_table.get_displayed_columns()).is_equal([&"name", &"price", &"color"])
	assert_object(weight.get_table()).is_null()
	assert_object(_table.get_column(&"weight")).is_null()
	assert_that(_table.get_cell_value(&"sword", &"weight")).is_equal(3.5)
	_table.columns.clear()
	assert_int(_table.columns.size()).is_equal(3)


func test_a_column_or_a_column_id_is_only_added_once() -> void:
	assert_error(func() -> void: _table.add_column(DataTableColumn.new(&"name"))) \
			.is_push_error('A column with the ID "name" is already in the table.')
	var other_table: DataTable = auto_free(DataTable.new())
	var columns: Array[DataTableColumn] = [_table.get_column(&"price")]
	assert_error(func() -> void: other_table.columns = columns) \
			.is_push_error('The column "price" is already in another table.')
	assert_array(other_table.columns).is_empty()
	assert_int(_table.columns.size()).is_equal(3)


func test_hidden_columns_and_frozen_columns() -> void:
	var price := _table.get_column(&"price")
	_table.set_active_cell(&"sword", &"price")
	price.visible = false
	assert_array(_table.get_displayed_columns()).is_equal([&"name", &"color"])
	assert_object(_table.get_column(&"price")).is_same(price)
	assert_float(_table.get_column_width(&"price")).is_equal(0.0)
	assert_str(_table.get_active_column()).is_empty()

	var color := _table.get_column(&"color")
	color.frozen = true
	assert_array(_table.get_displayed_columns()).is_equal([&"color", &"name"])
	assert_object(_table.columns[2]).is_same(color)


func test_column_widths_fit_the_title_unless_set() -> void:
	var column := _table.get_column(&"name")
	column.min_width = 0.0
	var title_width := _table.get_column_width(&"name")
	assert_float(title_width).is_greater(0.0)
	column.title = ""
	assert_float(_table.get_column_width(&"name")).is_equal(title_width)
	column.width = 120.0
	assert_float(_table.get_column_width(&"name")).is_equal(120.0)
	column.min_width = 150.0
	assert_float(_table.get_column_width(&"name")).is_equal(150.0)

	var motion := InputEventMouseMotion.new()
	motion.position = _table.get_header_rect(&"name").get_center()
	_table._gui_input(motion)
	assert_str(_table.tooltip_text).is_equal("Name")


func test_expanded_columns_share_the_space_left() -> void:
	for column in _table.columns:
		column.width = 100.0
		column.expand = column.id != &"name"
		column.expand_ratio = 3.0 if column.id == &"color" else 1.0
	assert_float(_table.get_column_width(&"name")).is_equal(100.0)
	assert_float(_table.get_column_width(&"price")).is_equal(225.0)
	assert_float(_table.get_column_width(&"color")).is_equal(475.0)
	_table.size.x = 1000.0
	assert_float(_table.get_column_width(&"price")).is_equal(275.0)
	assert_float(_table.get_column_width(&"color")).is_equal(625.0)
	_table.scroll_fit_content_width = true
	assert_float(_table.get_combined_minimum_size().x).is_equal(300.0)


func test_columns_update_their_cache_when_needed() -> void:
	var column := CacheColumn.new(&"weight")
	_table.add_column(column)
	assert_int(column.cache_updates).is_equal(1)
	column.emit_changed()
	_table.set_rows({ })
	_table.notification(Control.NOTIFICATION_THEME_CHANGED)
	_table.notification(Node.NOTIFICATION_TRANSLATION_CHANGED)
	assert_int(column.cache_updates).is_equal(5)
	_table.remove_column(&"weight")
	column.emit_changed()
	assert_int(column.cache_updates).is_equal(5)


func test_setting_a_column_property_emits_changed() -> void:
	var column := DataTableColumn.new(&"weight")
	var emitted := { "count": 0 }
	column.changed.connect(func() -> void: emitted.count += 1)
	var values: Dictionary[StringName, Variant] = {
		&"id": &"mass",
		&"title": "Mass",
		&"alignment": HORIZONTAL_ALIGNMENT_RIGHT,
		&"visible": false,
		&"frozen": true,
		&"read_only": true,
		&"width": 80.0,
		&"min_width": 20.0,
		&"expand": true,
		&"expand_ratio": 2.0,
	}
	var exported := PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_EDITOR
	for property in column.get_property_list():
		if (property.usage & exported) == exported:
			assert_bool(values.has(StringName(property.name))).override_failure_message(
				"No value to test the property %s with" % property.name,
			).is_true()
	for property: StringName in values:
		column.set(property, values[property])
	assert_int(emitted.count).is_equal(values.size())


func test_resizing_a_column_does_not_update_its_cache() -> void:
	var column := CacheColumn.new(&"weight")
	_table.add_column(column)
	var header := _table.get_header_rect(&"weight")
	var divider := Vector2(header.end.x, header.get_center().y)
	var width := _table.get_column_width(&"weight")
	var motion := InputEventMouseMotion.new()
	motion.position = divider
	_table._gui_input(motion)
	var press := InputEventMouseButton.new()
	press.position = divider
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	_table._gui_input(press)
	motion.position = divider + Vector2(40.0, 0.0)
	_table._gui_input(motion)
	assert_float(column.width).is_equal_approx(width + 40.0, 1.0)
	assert_int(column.cache_updates).is_equal(1)


func test_columns_show_their_values_as_read_only_text_by_default() -> void:
	var column := _table.get_column(&"price")
	assert_bool(column.resource_local_to_scene).is_true()
	assert_str(column._get_text(null)).is_empty()
	assert_str(column._get_text(Vector2i(1, 2))).is_equal("(1, 2)")
	assert_that(column._get_sort_key(10)).is_equal(10)
	assert_that(column._get_sort_key(Vector2i(1, 2))).is_equal("(1, 2)")
	assert_str(column._get_filter_text(1.5)).is_equal("1.5")
	assert_str(column._get_tooltip(&"potion", 10)).is_equal("10")
	assert_bool(column.is_cell_editable(&"potion")).is_true()
	assert_bool(_table.edit_cell(&"potion", &"price")).is_false()


func test_columns_give_the_keys_that_sort_and_filter_their_cells() -> void:
	var columns: Array[DataTableColumn] = [LengthColumn.new(&"name", "Name")]
	_table.columns = columns
	_table.sort_column = &"name"
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion", &"elixir"])
	_table.filter_column = &"name"
	_table.filter_text = "noi"
	assert_array(_table.get_displayed_rows()).is_equal([&"potion"])


func test_columns_give_the_tooltips_of_their_cells() -> void:
	var columns: Array[DataTableColumn] = [LengthColumn.new(&"name", "Name")]
	_table.columns = columns
	var motion := InputEventMouseMotion.new()
	motion.position = _get_cell_center(&"sword", &"name")
	_table._gui_input(motion)
	assert_str(_table.tooltip_text).is_equal("sword: Sword")


func test_filter_is_case_insensitive_and_applied_on_set_rows() -> void:
	_table.filter_column = &"name"
	_table.filter_text = "O"
	_table.set_rows(
		{
			&"potion": { &"name": "Potion", &"price": 10 },
			&"sword": { &"name": "Sword", &"price": 30 },
			&"elixir": { &"name": "Elixir", &"price": 5 },
		},
	)
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword"])
	assert_str(_table.filter_column).is_equal("name")
	assert_str(_table.filter_text).is_equal("O")
	assert_bool(_table.has_row(&"elixir")).is_true()
	assert_array(_table.get_rows()).is_equal([&"potion", &"sword", &"elixir"])


func test_filter_on_an_unknown_column_keeps_every_row() -> void:
	_table.filter_column = &"weight"
	_table.filter_text = "heavy"
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])
	assert_str(_table.filter_column).is_equal("weight")


func test_filter_on_a_removed_column_is_cleared() -> void:
	_table.filter_column = &"price"
	_table.filter_text = "3"
	assert_array(_table.get_displayed_rows()).is_equal([&"sword"])
	var columns: Array[DataTableColumn] = [DataTableColumn.new(&"name", "Name")]
	_table.columns = columns
	assert_str(_table.filter_column).is_empty()
	assert_str(_table.filter_text).is_empty()
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])

	_table.filter_column = &"name"
	_table.filter_text = "o"
	_table.remove_column(&"name")
	assert_str(_table.filter_column).is_empty()
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])


func test_filtering_keeps_the_sort() -> void:
	_table.sort_column = &"price"
	_table.sort_ascending = false
	_table.filter_column = &"name"
	_table.filter_text = "o"
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion"])
	_table.filter_text = ""
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion", &"elixir"])


func test_changing_the_filter_does_not_sort_again() -> void:
	var column := _set_rank_column()
	_table.sort_column = &"price"
	_table.filter_column = &"name"
	column.sort_key_count = 0
	_table.filter_text = "o"
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword"])
	_table.filter_text = ""
	assert_array(_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])
	assert_int(column.sort_key_count).is_zero()


func test_changing_the_filter_sorts_again_after_a_sorted_value_changes() -> void:
	_table.sort_column = &"price"
	_table.filter_column = &"name"
	_table.set_cell_value(&"elixir", &"price", 50)
	_table.filter_text = "i"
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"elixir"])
	_table.set_row(&"potion", { &"name": "Potion", &"price": 60 })
	_table.filter_text = ""
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"elixir", &"potion"])


func test_changing_the_filter_keeps_the_added_and_removed_rows() -> void:
	_table.sort_column = &"price"
	_table.filter_column = &"name"
	_table.filter_text = "o"
	_table.set_row(&"bow", { &"name": "Bow", &"price": 20 })
	_table.set_row(&"club", { &"name": "Club", &"price": 1 })
	_table.remove_row(&"potion")
	_table.filter_text = ""
	assert_array(_table.get_displayed_rows()).is_equal([&"club", &"elixir", &"bow", &"sword"])


func test_changing_the_filter_sorts_again_after_the_sort_column_is_replaced() -> void:
	_table.sort_column = &"name"
	_table.filter_column = &"price"
	_table.remove_column(&"name")
	_table.add_column(LengthColumn.new(&"name", "Name"))
	_table.filter_text = "0"
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion"])


func test_updating_the_displayed_rows_sorts_again() -> void:
	var column := _set_rank_column()
	_table.sort_column = &"price"
	column.ranks = { 5: 100 }
	_table.update_displayed_rows()
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])


func test_set_rows_keeps_the_selection_of_remaining_rows() -> void:
	_table.set_active_cell(&"sword", &"name")
	_table.set_rows({ &"sword": { &"name": "Sword" }, &"shield": { &"name": "Shield" } })
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])
	assert_str(_table.get_active_row()).is_equal("sword")

	_table.set_rows({ &"shield": { &"name": "Shield" } })
	assert_array(_table.get_selected_rows()).is_empty()
	assert_str(_table.get_active_row()).is_empty()


func test_set_active_cell_emits_the_changes_only() -> void:
	var events: Array[Array] = []
	_record_state_signals(events)
	_table.set_active_cell(&"potion", &"price")
	_table.set_active_cell(&"potion", &"price")
	_table.set_active_cell(&"", &"")
	assert_array(events).is_equal(
		[
			[&"selection_changed"],
			[&"active_cell_changed", &"potion", &"price"],
			[&"selection_changed"],
			[&"active_cell_changed", &"", &""],
		],
	)


func test_select_all() -> void:
	_table.select_all()
	assert_array(_table.get_selected_rows()).is_equal([&"potion", &"sword", &"elixir"])
	assert_str(_table.get_active_row()).is_equal("potion")


func test_select_all_skips_filtered_out_rows() -> void:
	_table.filter_column = &"name"
	_table.filter_text = "o"
	_table.set_rows(
		{
			&"potion": { &"name": "Potion" },
			&"sword": { &"name": "Sword" },
			&"elixir": { &"name": "Elixir" },
		},
	)
	_table.select_all()
	assert_array(_table.get_selected_rows()).is_equal([&"potion", &"sword"])


func test_set_and_remove_rows() -> void:
	_table.set_row(&"shield", { &"name": "Shield", &"price": 40 })
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir", &"shield"])
	_table.set_cell_value(&"shield", &"price", 45)
	assert_that(_table.get_cell_value(&"shield", &"price")).is_equal(45)

	_table.set_row(&"potion", { &"name": "Big Potion" })
	assert_that(_table.get_cell_value(&"potion", &"name")).is_equal("Big Potion")
	assert_that(_table.get_cell_value(&"potion", &"price")).is_null()

	_table.set_active_cell(&"sword", &"name")
	_table.remove_row(&"sword")
	assert_array(_table.get_displayed_rows()).not_contains([&"sword"])
	assert_array(_table.get_selected_rows()).is_empty()
	assert_str(_table.get_active_row()).is_empty()


func test_a_new_row_follows_the_sort_and_the_filter() -> void:
	_table.filter_column = &"name"
	_table.filter_text = "o"
	_table.update_displayed_rows()
	_table.sort_column = &"price"
	_table.set_row(&"bow", { &"name": "Bow", &"price": 20 })
	_table.set_row(&"club", { &"name": "Club", &"price": 1 })
	_table.set_row(&"torch", { &"name": "Torch", &"price": 2 })
	assert_array(_table.get_displayed_rows()).is_equal([&"torch", &"potion", &"bow", &"sword"])
	assert_array(_table.get_rows()).is_equal(
		[&"potion", &"sword", &"elixir", &"bow", &"club", &"torch"],
	)


func test_a_replaced_row_stays_in_place() -> void:
	_table.sort_column = &"price"
	_table.set_row(&"elixir", { &"name": "Big Elixir", &"price": 50 })
	assert_that(_table.get_row(&"elixir")).is_equal({ &"name": "Big Elixir", &"price": 50 })
	assert_array(_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])
	assert_array(_table.get_rows()).is_equal([&"potion", &"sword", &"elixir"])


func test_rows_move_only_when_the_displayed_rows_are_updated() -> void:
	_table.sort_column = &"price"
	_table.set_cell_value(&"elixir", &"price", 50)
	assert_array(_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])
	_table.update_displayed_rows()
	assert_array(_table.get_displayed_rows()).is_equal([&"potion", &"sword", &"elixir"])


func test_set_active_cell_selects_its_row_only() -> void:
	_table.set_selected_rows([&"potion", &"elixir"])
	_table.set_active_cell(&"sword", &"price")
	assert_str(_table.get_active_row()).is_equal("sword")
	assert_str(_table.get_active_column()).is_equal("price")
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])

	_table.set_active_cell(&"", &"price")
	assert_str(_table.get_active_row()).is_empty()
	assert_str(_table.get_active_column()).is_empty()
	assert_array(_table.get_selected_rows()).is_empty()


func test_set_selected_rows_keeps_the_display_order_and_the_active_cell() -> void:
	_table.set_active_cell(&"potion", &"name")
	_table.set_selected_rows([&"elixir", "sword", &"shield"])
	assert_array(_table.get_selected_rows()).is_equal([&"sword", &"elixir"])
	assert_bool(_table.is_row_selected(&"potion")).is_false()
	assert_bool(_table.is_row_selected(&"elixir")).is_true()
	assert_str(_table.get_active_row()).is_equal("potion")


func test_deselect_all_keeps_the_active_cell() -> void:
	_table.select_all()
	_table.deselect_all()
	assert_array(_table.get_selected_rows()).is_empty()
	assert_str(_table.get_active_row()).is_equal("potion")


func test_select_mode_limits_the_selection() -> void:
	_table.select_mode = DataTable.SelectMode.SELECT_SINGLE
	_table.set_selected_rows([&"elixir", &"sword"])
	assert_array(_table.get_selected_rows()).is_equal([&"elixir"])
	_table.select_all()
	assert_array(_table.get_selected_rows()).is_equal([&"elixir"])

	_table.select_mode = DataTable.SelectMode.SELECT_NONE
	_table.set_selected_rows([&"sword"])
	assert_array(_table.get_selected_rows()).is_empty()
	_table.set_active_cell(&"sword", &"name")
	assert_str(_table.get_active_row()).is_equal("sword")
	assert_array(_table.get_selected_rows()).is_empty()


func test_rows_filtered_out_are_no_longer_active_or_selected() -> void:
	_table.select_all()
	_table.filter_column = &"name"
	_table.filter_text = "o"
	_table.update_displayed_rows()
	assert_array(_table.get_selected_rows()).is_equal([&"potion", &"sword"])

	_table.set_active_cell(&"sword", &"name")
	_table.filter_column = &"name"
	_table.filter_text = "elixir"
	_table.update_displayed_rows()
	assert_str(_table.get_active_row()).is_empty()
	assert_str(_table.get_active_column()).is_empty()
	assert_array(_table.get_selected_rows()).is_empty()


func test_selection_changed_follows_removed_and_filtered_out_rows() -> void:
	var events: Array[Array] = []
	_table.set_selected_rows([&"potion", &"sword"])
	_record_state_signals(events)
	_table.remove_row(&"elixir")
	assert_array(events).is_equal([[&"displayed_rows_changed"]])
	_table.remove_row(&"sword")
	_table.filter_column = &"name"
	_table.filter_text = "shield"
	_table.update_displayed_rows()
	assert_array(events).is_equal(
		[
			[&"displayed_rows_changed"],
			[&"displayed_rows_changed"],
			[&"selection_changed"],
			[&"displayed_rows_changed"],
			[&"selection_changed"],
		],
	)
	assert_array(_table.get_selected_rows()).is_empty()


func test_displayed_rows_changed_only_when_they_change() -> void:
	var events: Array[Array] = []
	_record_state_signals(events)
	_table.sort_column = &"price"
	_table.sort_column = &"price"
	_table.set_cell_value(&"potion", &"price", 1)
	_table.update_displayed_rows()
	_table.set_row(&"shield", { &"price": 40 })
	assert_array(events).is_equal(
		[[&"displayed_rows_changed"], [&"displayed_rows_changed"], [&"displayed_rows_changed"]],
	)


func test_clicking_a_cell_moves_the_active_cell_then_emits_cell_clicked() -> void:
	var events: Array[Array] = []
	_record_state_signals(events)
	var position := _get_cell_center(&"sword", &"price")
	_click(position)
	assert_array(events).is_equal(
		[
			[&"selection_changed"],
			[&"active_cell_changed", &"sword", &"price"],
			[&"cell_clicked", &"sword", &"price", position, MOUSE_BUTTON_LEFT],
		],
	)
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])


func test_right_click_keeps_the_selection_of_a_selected_row() -> void:
	_table.select_all()
	_click(_get_cell_center(&"elixir", &"name"), MOUSE_BUTTON_RIGHT)
	assert_str(_table.get_active_row()).is_equal("elixir")
	assert_array(_table.get_selected_rows()).is_equal([&"potion", &"sword", &"elixir"])

	_table.set_selected_rows([&"potion"])
	_click(_get_cell_center(&"sword", &"price"), MOUSE_BUTTON_RIGHT)
	assert_str(_table.get_active_column()).is_equal("price")
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])


func test_ctrl_click_that_removes_a_row_moves_the_active_cell_to_a_selected_one() -> void:
	_click(_get_cell_center(&"potion", &"name"))
	_click(_get_cell_center(&"elixir", &"price"), MOUSE_BUTTON_LEFT, true)
	_click(_get_cell_center(&"sword", &"price"), MOUSE_BUTTON_LEFT, true)
	assert_str(_table.get_active_row()).is_equal("sword")

	# Removing another row leaves the active cell in its row.
	_click(_get_cell_center(&"potion", &"price"), MOUSE_BUTTON_LEFT, true)
	assert_str(_table.get_active_row()).is_equal("sword")
	_click(_get_cell_center(&"sword", &"price"), MOUSE_BUTTON_LEFT, true)
	assert_str(_table.get_active_row()).is_equal("elixir")
	assert_array(_table.get_selected_rows()).is_equal([&"elixir"])

	# Without any other selected row, it stays on the clicked cell.
	_click(_get_cell_center(&"elixir", &"price"), MOUSE_BUTTON_LEFT, true)
	assert_str(_table.get_active_row()).is_equal("elixir")
	assert_array(_table.get_selected_rows()).is_empty()


func test_selected_cells_are_marked_except_the_active_one() -> void:
	var style := RecordedStyle.new()
	_table.add_theme_stylebox_override(&"selected_cell", style)
	_table.set_active_cell(&"sword", &"price")
	_table.set_selected_rows([&"potion", &"sword"])
	assert_array(await _get_drawn_cells(style)).is_equal([[&"potion", &"price"]])

	# The active cell is out of the selection, and edited alone.
	_table.set_selected_rows([&"potion", &"elixir"])
	assert_array(await _get_drawn_cells(style)).is_empty()


func test_double_clicking_a_cell_that_cant_be_edited_emits_cell_activated() -> void:
	_table.get_column(&"name").read_only = true
	var events: Array[Array] = []
	_record_state_signals(events)
	var position := _get_cell_center(&"potion", &"name")
	_click(position)
	_click(position)
	assert_array(events.back()).is_equal([&"cell_activated", &"potion", &"name"])


func test_clicks_on_headers_and_empty_space() -> void:
	var events: Array[Array] = []
	_record_state_signals(events)
	var price_cell := _get_cell_center(&"potion", &"price")
	var price_header := Vector2(price_cell.x, _table._header_height / 2.0)
	var below_rows := Vector2(price_cell.x, _get_cell_center(&"elixir", &"price").y + 100.0)
	var after_headers := Vector2(_table.size.x - 50.0, price_header.y)
	_click(price_header, MOUSE_BUTTON_RIGHT)
	_click(below_rows)
	await get_tree().create_timer(0.5).timeout
	_click(after_headers)
	assert_array(events).is_equal(
		[
			[&"header_clicked", &"price", price_header, MOUSE_BUTTON_RIGHT],
			[&"empty_clicked", below_rows, MOUSE_BUTTON_LEFT],
			[&"empty_clicked", after_headers, MOUSE_BUTTON_LEFT],
		],
	)


## Records the signals that report a change of state or a click, with their arguments.
func _set_rank_column() -> RankColumn:
	var column := RankColumn.new(&"price", "Price")
	_table.remove_column(&"price")
	_table.add_column(column)
	return column


func _record_state_signals(events: Array[Array]) -> void:
	_table.active_cell_changed.connect(
		func(row: StringName, column: StringName) -> void:
			events.append([&"active_cell_changed", row, column])
	)
	_table.selection_changed.connect(func() -> void: events.append([&"selection_changed"]))
	_table.displayed_rows_changed.connect(
		func() -> void: events.append([&"displayed_rows_changed"])
	)
	_table.cell_clicked.connect(
		func(row: StringName, column: StringName, at_position: Vector2, button: int) -> void:
			events.append([&"cell_clicked", row, column, at_position, button])
	)
	_table.cell_activated.connect(
		func(row: StringName, column: StringName) -> void:
			events.append([&"cell_activated", row, column])
	)
	_table.header_clicked.connect(
		func(column: StringName, at_position: Vector2, button: int) -> void:
			events.append([&"header_clicked", column, at_position, button])
	)
	_table.empty_clicked.connect(
		func(at_position: Vector2, button: int) -> void:
			events.append([&"empty_clicked", at_position, button])
	)


func _get_cell_center(row: StringName, column: StringName) -> Vector2:
	return _table.get_cell_rect(row, column).get_center()


## Presses then releases a mouse button over the table.
func _click(
	at_position: Vector2,
	button_index := MOUSE_BUTTON_LEFT,
	ctrl_pressed := false,
) -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at_position
		event.button_index = button_index
		event.ctrl_pressed = ctrl_pressed
		event.pressed = is_pressed
		_table._gui_input(event)


## The cells that a [RecordedStyle] is drawn in, once the table is drawn again.
func _get_drawn_cells(style: RecordedStyle) -> Array[Array]:
	await get_tree().process_frame
	style.rects.clear()
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var cells: Array[Array] = []
	for rect in style.rects:
		var center := rect.get_center()
		cells.append([_table.get_row_at_position(center), _table.get_column_at_position(center)])
	return cells


func test_edit_cell_opens_the_editor_of_the_column_over_the_cell() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	assert_bool(_table.edit_cell(&"sword", &"name")).is_true()
	assert_bool(_table.is_editing()).is_true()
	assert_str(_table.get_active_row()).is_equal("sword")
	assert_object(column.editor.get_parent()).is_same(_table)
	assert_vector(column.editor.position).is_equal(_table.get_cell_rect(&"sword", &"name").position)

	var editor := column.editor
	editor.text_submitted.emit("Saber")
	assert_bool(_table.is_editing()).is_false()
	assert_bool(editor.is_queued_for_deletion()).is_true()
	assert_bool(editor.visible).is_false()
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Saber")
	assert_array(edits).is_equal([[&"sword", &"name", "Sword", "Saber"]])


func test_an_edit_that_changes_nothing_emits_nothing() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	_table.edit_cell(&"sword", &"name")
	column.commit_edit("Sword")
	assert_bool(_table.is_editing()).is_false()

	_table.edit_cell(&"sword", &"name")
	column.preview_edit("Saber")
	_table.cancel_edit()
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")
	column.commit_edit("Saber")
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")
	assert_array(edits).is_empty()


func test_committing_an_edit_changes_the_selected_cells() -> void:
	var column := _set_edited_column()
	var emissions: Array[Array] = []
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], refused: Array[Dictionary]) -> void:
			emissions.append([edits, refused])
	)
	_table.set_active_cell(&"elixir", &"name")
	_table.set_selected_rows([&"potion", &"elixir"])
	_table.edit_cell(&"elixir", &"name")
	# The value that the active cell already has.
	column.commit_edit("Elixir")
	assert_that(_table.get_cell_value(&"potion", &"name")).is_equal("Elixir")
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")
	var edit := {
		&"row": &"potion",
		&"column": &"name",
		&"old_value": "Potion",
		&"new_value": "Elixir",
	}
	assert_array(emissions).is_equal([[[edit], []]])


func test_an_active_cell_out_of_the_selection_is_edited_alone() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	_table.set_active_cell(&"sword", &"name")
	_table.set_selected_rows([&"potion", &"elixir"])
	_table.edit_cell(&"sword", &"name")
	column.commit_edit("Saber")
	assert_array(edits).is_equal([[&"sword", &"name", "Sword", "Saber"]])


func test_selected_cells_that_cant_be_edited_are_refused() -> void:
	var column := _set_edited_column()
	column.locked_row = &"potion"
	_table.set_row(&"shield", { })
	var refused_cells: Array[Array] = []
	_table.cells_edited.connect(
		func(_edits: Array[Dictionary], refused: Array[Dictionary]) -> void:
			for edit in refused:
				refused_cells.append([edit.row, edit.old_value, edit.new_value])
	)
	_table.set_active_cell(&"sword", &"name")
	_table.select_all()
	_table.edit_cell(&"sword", &"name")
	column.commit_edit("Saber")
	assert_array(refused_cells).is_equal([[&"potion", "Potion", "Saber"], [&"shield", null, "Saber"]])
	assert_that(_table.get_cell_value(&"potion", &"name")).is_equal("Potion")
	assert_bool(_table.has_cell(&"shield", &"name")).is_false()
	assert_that(_table.get_cell_value(&"elixir", &"name")).is_equal("Saber")


func test_delete_and_backspace_reset_the_selected_cells() -> void:
	var column := _set_edited_column()
	column.is_handling_input = false
	var edits: Array[Dictionary] = []
	_table.cells_edited.connect(
		func(changes: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			edits.append_array(changes)
	)
	_table.grab_focus()
	_table.set_active_cell(&"elixir", &"name")
	_table.set_selected_rows([&"potion", &"elixir"])
	for keycode: Key in [KEY_DELETE, KEY_BACKSPACE]:
		edits.clear()
		_press_key(keycode)
		# The table doesn't know the default values.
		assert_array(edits).is_equal(
			[
				{ &"row": &"potion", &"column": &"name", &"old_value": "Potion" },
				{ &"row": &"elixir", &"column": &"name", &"old_value": "Elixir" },
			],
		)
		assert_that(_table.get_cell_value(&"potion", &"name")).is_equal("Potion")

	# A shortcut that deletes the rows, for example.
	edits.clear()
	_press_key(KEY_BACKSPACE, true)
	assert_array(edits).is_empty()


func test_cells_that_cant_be_edited_get_no_editor() -> void:
	var column := _set_edited_column()
	column.locked_row = &"potion"
	_table.set_row(&"shield", { })
	assert_bool(_table.edit_cell(&"potion", &"name")).is_false()
	assert_bool(_table.edit_cell(&"shield", &"name")).is_false()
	column.read_only = true
	assert_bool(_table.edit_cell(&"sword", &"name")).is_false()
	column.read_only = false
	_table.editable = false
	assert_bool(_table.edit_cell(&"sword", &"name")).is_false()
	assert_bool(column.is_cell_editable(&"sword")).is_false()
	_table.editable = true
	assert_bool(column.is_cell_editable(&"sword")).is_true()
	assert_bool(_table.is_editing()).is_false()


func test_removing_the_edited_row_or_column_cancels_the_edit() -> void:
	var column := _set_edited_column()
	_table.edit_cell(&"sword", &"name")
	var editor := column.editor
	_table.remove_row(&"sword")
	assert_bool(_table.is_editing()).is_false()
	assert_bool(editor.is_queued_for_deletion()).is_true()
	assert_bool(editor.visible).is_false()

	_table.edit_cell(&"potion", &"name")
	_set_edited_column()
	assert_bool(_table.is_editing()).is_false()

	column = _table.get_column(&"name")
	_table.edit_cell(&"potion", &"name")
	column.visible = false
	assert_bool(_table.is_editing()).is_false()


func test_the_edit_ends_without_saving_when_the_table_leaves_the_tree() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	_table.edit_cell(&"sword", &"name")
	var editor := column.editor
	# As the text editors do, which save when they lose the focus.
	editor.focus_exited.connect(
		func() -> void:
			column.commit_edit(editor.text)
	)
	editor.text = "Saber"
	remove_child(_table)
	assert_bool(_table.is_editing()).is_false()
	assert_bool(editor.is_queued_for_deletion()).is_true()
	assert_array(edits).is_empty()
	add_child(_table)


func test_the_editor_can_finish_the_signal_that_ends_its_edit() -> void:
	var column := ClosingColumn.new(&"name", "Name")
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.edit_cell(&"sword", &"name")
	var editor := column.editor
	editor.close()
	assert_bool(_table.is_editing()).is_false()
	assert_bool(editor.is_in_tree_once_closed).is_true()
	assert_bool(editor.is_queued_for_deletion()).is_true()
	assert_bool(editor.visible).is_false()


func test_a_press_the_column_handles_captures_the_mouse_until_released() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	_table.select_all()
	var cell := _table.get_cell_rect(&"sword", &"name")
	_press(cell.get_center())
	assert_bool(_table.is_editing()).is_true()
	assert_str(_table.get_active_row()).is_equal("sword")
	assert_array(_table.get_selected_rows()).is_equal([&"potion", &"sword", &"elixir"])

	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(cell.end.x + 50.0, cell.end.y + 100.0)
	_table._gui_input(motion)
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")
	_release(motion.position)
	assert_bool(_table.is_editing()).is_false()
	assert_array(column.inputs).is_equal(
		[
			[&"InputEventMouseButton", &"sword", "Sword"],
			[&"InputEventMouseMotion", &"sword", "Sword"],
			[&"InputEventMouseButton", &"sword", motion.position.x],
		],
	)
	assert_array(edits).is_equal(
		[
			[&"potion", &"name", "Potion", motion.position.x],
			[&"sword", &"name", "Sword", motion.position.x],
			[&"elixir", &"name", "Elixir", motion.position.x],
		],
	)


func test_escape_cancels_the_edit_that_captures_the_mouse() -> void:
	var column := _set_edited_column()
	var edits: Array[Array] = []
	_record_edits(edits)
	_table.grab_focus()
	var position := _get_cell_center(&"sword", &"name")
	_press(position)
	column.preview_edit("Saber")
	column.is_handling_input = false
	_press_key(KEY_ESCAPE)
	assert_bool(_table.is_editing()).is_false()
	assert_str(_table.get_active_row()).is_equal("sword")
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])
	column.is_handling_input = true
	_release(position)
	assert_array(edits).is_empty()


func test_an_edit_still_going_on_after_the_release_is_canceled() -> void:
	var column := _set_edited_column()
	column.is_committing_on_release = false
	var position := _get_cell_center(&"sword", &"name")
	_press(position)
	_release(position)
	assert_bool(_table.is_editing()).is_false()
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("Sword")


func test_a_press_the_column_doesnt_handle_is_a_normal_click() -> void:
	var column := _set_edited_column()
	column.is_handling_input = false
	_table.select_all()
	_click(_get_cell_center(&"sword", &"name"))
	assert_bool(_table.is_editing()).is_false()
	assert_int(column.inputs.size()).is_equal(1)
	assert_array(_table.get_selected_rows()).is_equal([&"sword"])


func test_key_presses_go_to_the_column_of_the_active_cell_first() -> void:
	var column := _set_edited_column()
	_table.grab_focus()
	_table.set_active_cell(&"sword", &"name")
	var events: Array[Array] = []
	_record_state_signals(events)
	_press_key(KEY_ENTER)
	assert_that(_table.get_cell_value(&"sword", &"name")).is_equal("key")
	assert_bool(_table.is_editing()).is_false()

	column.is_handling_input = false
	_press_key(KEY_ENTER)
	assert_bool(_table.is_editing()).is_true()
	assert_array(events).is_empty()


func test_double_clicking_a_cell_opens_its_editor() -> void:
	var column := _set_edited_column()
	column.is_handling_input = false
	var events: Array[Array] = []
	_record_state_signals(events)
	var position := _get_cell_center(&"potion", &"name")
	_click(position)
	_click(position)
	assert_bool(_table.is_editing()).is_true()
	assert_array(events.back()).is_equal([&"cell_clicked", &"potion", &"name", position, 1])


func test_double_clicking_a_selected_cell_edits_it_alone() -> void:
	var column := _set_edited_column()
	column.is_handling_input = false
	_table.select_all()
	var position := _get_cell_center(&"sword", &"name")
	_click(position)
	_click(position)
	assert_bool(_table.is_editing()).is_true()
	var edits: Array[Array] = []
	_record_edits(edits)
	column.commit_edit("Saber")
	assert_array(edits).is_equal([[&"sword", &"name", "Sword", "Saber"]])


## Replaces the name column with an [EditedColumn], and returns it.
func _set_edited_column() -> EditedColumn:
	var column := EditedColumn.new(&"name", "Name")
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	return column


func _record_edits(edits: Array[Array]) -> void:
	_table.cells_edited.connect(
		func(changes: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in changes:
				edits.append([edit.row, edit.column, edit.old_value, edit.get(&"new_value")])
	)


func _press(at_position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at_position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = true
	_table._gui_input(event)


func _release(at_position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at_position
	event.button_index = MOUSE_BUTTON_LEFT
	_table._gui_input(event)


func _press_key(keycode: Key, ctrl_pressed := false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = ctrl_pressed
	event.pressed = true
	_table._gui_input(event)


func test_scroll_vertical_set_before_the_layout_is_applied_with_it() -> void:
	var table: DataTable = auto_free(DataTable.new())
	table.scroll_vertical = 2.5
	assert_float(table.scroll_vertical).is_equal(2.5)
	add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	table.size = Vector2(400.0, 200.0)
	var columns: Array[DataTableColumn] = [DataTableColumn.new(&"name", "Name")]
	table.columns = columns
	table.set_rows(_get_numbered_rows(50))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(table.scroll_vertical).is_equal(2.5)
	assert_float(table.get_v_scroll_bar().value).is_equal(2.5 * table._row_height)


func test_ensure_cell_visible_scrolls_to_the_cell() -> void:
	_table.set_rows(_get_numbered_rows(50))
	await get_tree().process_frame
	assert_that(_table.get_cell_rect(&"row_40", &"name")).is_equal(Rect2())
	_table.ensure_cell_visible(&"row_40", &"name")
	assert_float(_table.scroll_vertical).is_greater(0.0)
	var rect := _table.get_cell_rect(&"row_40", &"name")
	assert_bool(rect.has_area()).is_true()
	assert_float(rect.end.y).is_less_equal(_table.size.y)
	assert_str(_table.get_row_at_position(rect.get_center())).is_equal("row_40")


func test_positions_and_rects_of_cells_and_headers() -> void:
	var cell := _table.get_cell_rect(&"sword", &"price")
	var header := _table.get_header_rect(&"price")
	assert_float(cell.position.x).is_equal(header.position.x)
	assert_float(cell.size.x).is_equal(header.size.x)
	assert_float(header.position.y).is_equal(0.0)
	assert_float(cell.position.y).is_equal(header.end.y + cell.size.y)
	assert_str(_table.get_column_at_position(header.get_center())).is_equal("price")
	assert_str(_table.get_column_at_position(cell.get_center())).is_equal("price")
	assert_str(_table.get_row_at_position(cell.get_center())).is_equal("sword")
	assert_str(_table.get_row_at_position(header.get_center())).is_empty()
	assert_str(_table.get_row_at_position(Vector2(-1.0, cell.get_center().y))).is_empty()
	assert_that(_table.get_cell_rect(&"shield", &"price")).is_equal(Rect2())


func test_hidden_headers_leave_their_space_to_the_rows() -> void:
	_table.header_visible = false
	assert_that(_table.get_header_rect(&"price")).is_equal(Rect2())
	assert_float(_table.get_cell_rect(&"potion", &"price").position.y).is_equal(0.0)


func test_fitting_the_content_sets_the_minimum_size() -> void:
	assert_that(_table.get_combined_minimum_size()).is_equal(Vector2.ZERO)
	_table.scroll_fit_content_height = true
	_table.scroll_fit_content_width = true
	var width := 0.0
	for column in _table.columns:
		width += _table.get_column_width(column.id)
	assert_that(_table.get_combined_minimum_size()).is_equal(
		Vector2(width, _table._header_height + 3 * _table._row_height),
	)


func test_columns_can_be_resized_unless_disabled() -> void:
	var header := _table.get_header_rect(&"name")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(header.end.x, header.get_center().y)
	_table._gui_input(motion)
	assert_int(_table.mouse_default_cursor_shape).is_equal(Control.CURSOR_HSPLIT)
	_table.column_resizing_enabled = false
	_table._gui_input(motion)
	assert_int(_table.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)


func _get_numbered_rows(count: int) -> Dictionary:
	var rows := { }
	for i in count:
		rows[StringName("row_%d" % i)] = { &"name": "Row %d" % i }
	return rows


func test_the_sort_icon_sorts_unless_sorting_is_disabled() -> void:
	var header := _table.get_header_rect(&"price")
	var icon_size := _table._sort_icon.get_size()
	var icon_center := Vector2(
		header.end.x - _table.get_cell_margin() - icon_size.x / 2.0,
		header.get_center().y,
	)
	_click(icon_center)
	assert_str(_table.sort_column).is_equal("price")
	assert_bool(_table.sort_ascending).is_true()
	await get_tree().create_timer(0.5).timeout
	_click(icon_center)
	assert_bool(_table.sort_ascending).is_false()
	assert_array(_table.get_displayed_rows()).is_equal([&"sword", &"potion", &"elixir"])

	_table.sorting_enabled = false
	await get_tree().create_timer(0.5).timeout
	_click(icon_center)
	assert_bool(_table.sort_ascending).is_false()


func test_double_clicking_a_header_filters_unless_filtering_is_disabled() -> void:
	var header_center := _table.get_header_rect(&"name").get_center()
	_table.filtering_enabled = false
	_click(header_center)
	_click(header_center)
	assert_bool(_table._filter_line_edit.visible).is_false()

	_table.filtering_enabled = true
	await get_tree().create_timer(0.5).timeout
	_click(header_center)
	_click(header_center)
	assert_bool(_table._filter_line_edit.visible).is_true()
	_table._filter_line_edit.text_submitted.emit("sw")
	assert_str(_table.filter_column).is_equal("name")
	assert_str(_table.filter_text).is_equal("sw")
	assert_array(_table.get_displayed_rows()).is_equal([&"sword"])
