# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The registry tab's table, fed with a registry. It calls editor-only APIs, so these tests are
## skipped unless run inside the editor (see test/tools/run_tests_in_editor.gd).

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const RegistryTableView := Namespace.RegistryTableView
const RegistryIO := Namespace.RegistryIO
const DataTable := Namespace.DataTable
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData
const EditMenuAction := RegistryTableView.EditMenuAction

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _view: RegistryTableView
var _shop: Registry


func before_test() -> void:
	if not Engine.is_editor_hint():
		return
	_shop = load(Fixtures.SHOP_REGISTRY_PATH)
	# The view restores the sort and filter that the editor cache saved for the registry.
	RegistryCacheData.erase(_shop)
	_view = auto_free(Namespace.REGISTRY_TABLE_VIEW_SCENE.instantiate())
	add_child(_view)
	_view.current_registry = _shop


func after_test() -> void:
	if not Engine.is_editor_hint():
		return
	# Leaving the registry saves its view state.
	_view.current_registry = null
	RegistryCacheData.erase(_shop)
	clean_temp_dir()


@warning_ignore("unused_parameter")
func test_shows_one_row_per_entry(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# Sorted by string ID, the default view state.
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"elixir", &"potion", &"sword"])
	assert_that(_view.data_table.get_cell_value(&"sword", RegistryTableView.UID_COLUMN)).is_equal(
		Fixtures.SWORD_UID,
	)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(30)


@warning_ignore("unused_parameter")
func test_shows_the_properties_of_every_entry(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var column_ids: Array[StringName] = []
	for column: Namespace.DataTableColumn in _view.data_table.columns:
		column_ids.append(column.id)
	assert_array(column_ids).contains(
		[RegistryTableView.STRINGID_COLUMN, RegistryTableView.UID_COLUMN, &"price", &"kind"],
	)
	# Only the sword is a YardTestWeapon.
	assert_array(column_ids).contains([&"damage"])
	assert_that(_view.data_table.get_cell_value(&"potion", &"damage")).is_null()


@warning_ignore("unused_parameter")
func test_clearing_the_registry_empties_the_table(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.current_registry = null
	assert_array(_view.data_table.get_displayed_rows()).is_empty()
	assert_array(_view.data_table.columns).is_empty()


@warning_ignore("unused_parameter")
func test_editing_a_cell_sets_the_property_and_can_be_undone(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var sword: Resource = load(Fixtures.SWORD_UID)
	_edit([&"sword"], &"price", 45)
	assert_int(sword.get(&"price")).is_equal(45)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(45)

	_undo()
	assert_int(sword.get(&"price")).is_equal(30)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(30)


@warning_ignore("unused_parameter")
func test_editing_a_cell_updates_only_its_row(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# A price that the potion doesn't have: reloading the view would show its own again.
	_view.data_table.set_cell_value(&"potion", &"price", 99)
	_edit([&"sword"], &"price", 45)
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(99)

	_undo()
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(30)
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(99)


@warning_ignore("unused_parameter")
func test_editing_a_sub_resource_marks_its_entry_as_changed(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	var stats: Resource = potion.get(&"stats")
	var changes: Array = []
	# The editor saves the entry, and the sub-resource with it, only if the action calls the entry.
	potion.changed.connect(
		func() -> void:
			changes.append(stats.get(&"power")),
	)
	_view.show_subresource_path([&"stats"])
	_edit([&"potion"], &"power", 4)
	assert_array(changes).is_equal([4])

	_undo()
	assert_array(changes).is_equal([4, 3])


@warning_ignore("unused_parameter")
func test_filling_the_selected_cells_is_undone_at_once(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.data_table.select_all()
	assert_bool(_view.data_table.edit_cell(&"sword", &"price")).is_true()
	_view.data_table.get_column(&"price").commit_edit(50)
	assert_array(_get_prices()).is_equal([50, 50, 50])
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(50)

	_undo()
	assert_array(_get_prices()).is_equal([50, 10, 30])
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(10)


@warning_ignore("unused_parameter")
func test_resetting_cells_gives_them_their_default_value(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.data_table.set_selected_rows([&"potion", &"sword"])
	_view.data_table.reset_cells()
	assert_array(_get_prices()).is_equal([50, 0, 0])
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(0)

	# Nothing to undo when the cells already have it.
	var version := _get_undo_redo().get_version()
	_view.data_table.reset_cells()
	assert_int(_get_undo_redo().get_version()).is_equal(version)
	_undo()
	assert_array(_get_prices()).is_equal([50, 10, 30])


@warning_ignore("unused_parameter")
func test_each_cell_gets_its_own_copy_of_a_sub_resource(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	var sword: Resource = load(Fixtures.SWORD_UID)
	var elixir: Resource = load(Fixtures.ELIXIR_UID)
	var stats: Resource = potion.get(&"stats")
	_edit([&"elixir", &"sword"], &"stats", stats)
	for entry: Resource in [sword, elixir]:
		assert_object(entry.get(&"stats")).is_not_same(stats)
		assert_that(entry.get(&"stats").power).is_equal(stats.get(&"power"))
	assert_object(sword.get(&"stats")).is_not_same(elixir.get(&"stats"))
	_undo()


@warning_ignore("unused_parameter")
func test_a_value_fills_the_selected_columns_that_can_hold_it(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var potion: YardTestItem = load(Fixtures.POTION_UID)
	var sword: YardTestItem = load(Fixtures.SWORD_UID)
	# The columns between the price and the weight don't hold numbers.
	_select_block([&"potion", &"sword"], &"price", &"weight")
	_commit_in_active_cell(7)
	assert_array(_get_prices()).is_equal([50, 7, 7])
	assert_array([potion.weight, sword.weight]).is_equal([7.0, 7.0])
	assert_array([potion.kind, sword.kind]).is_equal([&"consumable", &"weapon"])
	await get_tree().process_frame
	assert_array(_get_toasts()).contains([tr("Cells set: %d, refused: %d") % [4, 4]])

	# The weights already are 7.0, which an int doesn't change.
	var version := _get_undo_redo().get_version()
	_commit_in_active_cell(7)
	assert_int(_get_undo_redo().get_version()).is_equal(version)
	assert_str(var_to_str(_view.data_table.get_cell_value(&"sword", &"weight"))).is_equal("7.0")

	_undo()
	assert_array(_get_prices()).is_equal([50, 10, 30])
	assert_array([potion.weight, sword.weight]).is_equal([0.0, 0.0])


@warning_ignore("unused_parameter")
func test_a_check_box_changes_the_selected_ones(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var potion: YardTestItem = load(Fixtures.POTION_UID)
	var sword: YardTestItem = load(Fixtures.SWORD_UID)
	_view.size = Vector2(1600.0, 400.0)
	await get_tree().process_frame
	_select_block([&"potion", &"sword"], &"is_stackable", &"is_cursed")
	_click(&"sword", &"is_stackable")
	assert_array([potion.is_stackable, potion.is_cursed]).is_equal([true, true])
	assert_array([sword.is_stackable, sword.is_cursed]).is_equal([true, true])
	assert_array(_view.data_table.get_selected_columns()).is_equal([&"is_stackable", &"is_cursed"])

	_undo()
	assert_array([potion.is_stackable, potion.is_cursed]).is_equal([false, false])
	assert_array([sword.is_stackable, sword.is_cursed]).is_equal([false, false])


@warning_ignore("unused_parameter")
func test_a_value_that_a_property_refuses_leaves_its_cell_unchanged(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var version := _get_undo_redo().get_version()
	_edit([&"potion", &"sword"], &"price", "expensive")
	assert_array(_get_prices()).is_equal([50, 10, 30])
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(30)
	assert_int(_get_undo_redo().get_version()).is_equal(version)


@warning_ignore("unused_parameter")
func test_a_string_id_is_only_edited_alone(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var registry := _new_registry([Fixtures.POTION_UID, Fixtures.SWORD_UID])
	_view.current_registry = registry
	_view.data_table.set_active_cell(&"sword", RegistryTableView.STRINGID_COLUMN)
	_view.data_table.select_all()
	_edit([&"potion", &"sword"], RegistryTableView.STRINGID_COLUMN, "saber")
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"sword"])
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"potion", &"sword"])
	assert_str(
		str(_view.data_table.get_cell_value(&"sword", RegistryTableView.STRINGID_COLUMN)),
	).is_equal("sword")

	_view.data_table.set_active_cell(&"sword", RegistryTableView.STRINGID_COLUMN)
	_edit([&"sword"], RegistryTableView.STRINGID_COLUMN, "saber")
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"saber"])

	_view.current_registry = null
	RegistryCacheData.erase(registry)


@warning_ignore("unused_parameter")
func test_a_resource_shown_in_several_rows_is_edited_once(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var dungeons: Registry = load(Fixtures.DUNGEONS_REGISTRY_PATH)
	RegistryCacheData.erase(dungeons)
	_view.current_registry = dungeons
	_view.show_subresource_path([&"rooms", &"loot"])
	# Both rooms hold the potion.
	var rows: Array[StringName] = [&"crypt:0:0", &"crypt:1:0"]
	_edit(rows, &"price", 12)
	assert_int(load(Fixtures.POTION_UID).price).is_equal(12)
	for row in rows:
		assert_that(_view.data_table.get_cell_value(row, &"price")).is_equal(12)

	_undo()
	assert_int(load(Fixtures.POTION_UID).price).is_equal(10)
	for row in rows:
		assert_that(_view.data_table.get_cell_value(row, &"price")).is_equal(10)
	_view.current_registry = null
	RegistryCacheData.erase(dungeons)


@warning_ignore("unused_parameter")
func test_cut_and_pasted_cells_are_each_undone_at_once(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"elixir", &"price")
	_view.data_table.set_selected_rows([&"elixir", &"potion"])
	_view.do_edit_menu_action(EditMenuAction.CUT_CELL_VALUE)
	assert_array(_get_prices()).is_equal([0, 0, 30])

	_view.data_table.set_active_cell(&"potion", &"price")
	_view.do_edit_menu_action(EditMenuAction.PASTE_TO_CELL)
	assert_array(_get_prices()).is_equal([0, 50, 10])
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(10)

	_undo()
	assert_array(_get_prices()).is_equal([0, 0, 30])
	_undo()
	assert_array(_get_prices()).is_equal([50, 10, 30])


@warning_ignore("unused_parameter")
func test_a_copied_value_fills_the_selected_cells(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.do_edit_menu_action(EditMenuAction.COPY_CELL_VALUE)
	_view.data_table.select_all()
	_view.do_edit_menu_action(EditMenuAction.PASTE_TO_CELL)
	assert_array(_get_prices()).is_equal([30, 30, 30])
	_undo()


@warning_ignore("unused_parameter")
func test_a_pasted_value_takes_the_type_of_its_property(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.data_table.copy()
	_view.data_table.set_active_cell(&"sword", &"weight")
	_view.data_table.paste()
	assert_float(load(Fixtures.SWORD_UID).weight).is_equal(30.0)
	assert_str(var_to_str(_view.data_table.get_cell_value(&"sword", &"weight"))).is_equal("30.0")
	_undo()


@warning_ignore("unused_parameter")
func test_a_pasted_text_fills_several_properties(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var potion: YardTestItem = load(Fixtures.POTION_UID)
	var sword: YardTestItem = load(Fixtures.SWORD_UID)
	DataTable._set_clipboard("7")
	_select_block([&"potion", &"sword"], &"price", &"kind")
	_view.do_edit_menu_action(EditMenuAction.PASTE_TO_CELL)
	assert_array(_get_prices()).is_equal([50, 7, 7])
	assert_array([potion.kind, sword.kind]).is_equal([&"7", &"7"])

	_undo()
	assert_array(_get_prices()).is_equal([50, 10, 30])
	assert_array([potion.kind, sword.kind]).is_equal([&"consumable", &"weapon"])


@warning_ignore("unused_parameter")
func test_a_pasted_text_that_a_column_cant_read_changes_nothing(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var version := _get_undo_redo().get_version()
	_paste("expensive", [&"potion", &"sword"], &"price")
	assert_array(_get_prices()).is_equal([50, 10, 30])
	assert_int(_get_undo_redo().get_version()).is_equal(version)


@warning_ignore("unused_parameter")
func test_an_array_pasted_as_text_takes_the_type_of_its_property(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var dungeons: Registry = load(Fixtures.DUNGEONS_REGISTRY_PATH)
	RegistryCacheData.erase(dungeons)
	_view.current_registry = dungeons
	_paste("[&\"damp\", &\"dark\"]", [&"crypt", &"tower"], &"tags")
	var crypt_tags: Array[StringName] = load(Fixtures.CRYPT_UID).tags
	var tower_tags: Array[StringName] = load(Fixtures.TOWER_UID).tags
	assert_array(crypt_tags).is_equal([&"damp", &"dark"])
	assert_array(tower_tags).is_equal([&"damp", &"dark"]).is_not_same(crypt_tags)

	_undo()
	assert_array(load(Fixtures.TOWER_UID).tags).is_empty()
	_view.current_registry = null
	RegistryCacheData.erase(dungeons)


@warning_ignore("unused_parameter")
func test_a_string_id_is_only_pasted_alone(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var registry := _new_registry([Fixtures.POTION_UID, Fixtures.SWORD_UID])
	_view.current_registry = registry
	_paste("mead\nsaber", [&"potion", &"sword"], RegistryTableView.STRINGID_COLUMN)
	_paste("mead\nsaber", [&"potion"], RegistryTableView.STRINGID_COLUMN)
	# The second one is past the end of the table.
	_paste("mead\nsaber", [&"sword"], RegistryTableView.STRINGID_COLUMN)
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"sword"])
	_paste("saber", [&"sword"], RegistryTableView.STRINGID_COLUMN)
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"saber"])

	_view.current_registry = null
	RegistryCacheData.erase(registry)


@warning_ignore("unused_parameter")
func test_the_ids_selected_with_other_cells_are_refused(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var registry := _new_registry([Fixtures.POTION_UID, Fixtures.SWORD_UID])
	_view.current_registry = registry
	_select_block([&"sword"], RegistryTableView.STRINGID_COLUMN, &"damage")
	_assert_clipboard_items(_get_clipboard_texts(3), [true, true, true])
	DataTable._set_clipboard("saber\t\t45")
	_view.data_table.paste()
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"sword"])
	assert_int(load(Fixtures.SWORD_UID).damage).is_equal(45)
	_undo()

	# A typed ID doesn't go in the texts.
	_select_block([&"sword"], RegistryTableView.STRINGID_COLUMN, &"kind")
	_commit_in_active_cell("saber")
	assert_array(registry.get_all_string_ids()).is_equal([&"potion", &"sword"])
	assert_str(load(Fixtures.SWORD_UID).kind).is_equal("weapon")

	_view.current_registry = null
	RegistryCacheData.erase(registry)


@warning_ignore("unused_parameter")
func test_the_menu_edits_the_selected_cells(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var menu := _view.edit_context_menu
	var idx := menu.get_item_index(EditMenuAction.EDIT_CELLS)
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.toggle_edit_menu_items(menu)
	assert_bool(menu.is_item_disabled(idx)).is_false()
	assert_str(menu.get_item_text(idx)).is_equal(tr("Edit Cell"))

	_view.data_table.select_all()
	_view.toggle_edit_menu_items(menu)
	assert_str(menu.get_item_text(idx)).is_equal(tr("Edit Cells (%s)") % 3)
	_view.do_edit_menu_action(EditMenuAction.EDIT_CELLS)
	await get_tree().process_frame
	assert_bool(_view.data_table.is_editing()).is_true()
	_view.data_table.cancel_edit()

	# A cell without its property, and IDs that can only be changed one at a time.
	for cell: Array in [[&"potion", &"damage"], [&"sword", RegistryTableView.STRINGID_COLUMN]]:
		_view.data_table.set_active_cell(cell[0], cell[1])
		_view.data_table.select_all()
		_view.toggle_edit_menu_items(menu)
		assert_bool(menu.is_item_disabled(idx)).is_true()


@warning_ignore("unused_parameter")
func test_the_actions_on_one_entry_are_disabled_for_several(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var menu := _view.edit_context_menu
	_view.data_table.set_active_cell(&"sword", &"price")
	for several_rows: bool in [false, true]:
		if several_rows:
			_view.data_table.select_all()
		_view.toggle_edit_menu_items(menu)
		for action: EditMenuAction in [
			EditMenuAction.COPY_STRING_ID,
			EditMenuAction.COPY_UID,
			EditMenuAction.SHOW_IN_FILESYSTEM,
		]:
			var idx := menu.get_item_index(action)
			assert_bool(menu.is_item_disabled(idx)).is_equal(several_rows)


@warning_ignore("unused_parameter")
func test_the_menu_tells_which_cells_can_be_cut_copied_and_pasted(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# For the active cell alone, then with all the rows selected. The potion has no damage.
	_assert_clipboard_actions(&"sword", &"price", [true, true, true], [true, true, true])
	_assert_clipboard_actions(&"potion", &"damage", [false, false, false], [true, true, true])
	_assert_clipboard_actions(
		&"sword",
		RegistryTableView.STRINGID_COLUMN,
		[false, true, true],
		[false, true, false],
	)


@warning_ignore("unused_parameter")
func test_the_menu_counts_the_cells_of_every_selected_column(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_select_block([&"potion", &"sword"], &"price", &"stats")
	_assert_clipboard_items(_get_clipboard_texts(6), [true, true, true])
	var menu := _view.edit_context_menu
	var edit_idx := menu.get_item_index(EditMenuAction.EDIT_CELLS)
	assert_str(menu.get_item_text(edit_idx)).is_equal(tr("Edit Cells (%s)") % 6)

	# The IDs can only be copied.
	_select_block([&"potion"], RegistryTableView.STRINGID_COLUMN, RegistryTableView.UID_COLUMN)
	_assert_clipboard_items(_get_clipboard_texts(2), [false, true, false])
	assert_bool(menu.is_item_disabled(edit_idx)).is_true()


@warning_ignore("unused_parameter")
func test_editing_an_entry_in_the_inspector_updates_only_its_row(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var sword: Resource = load(Fixtures.SWORD_UID)
	EditorInterface.inspect_object(sword)
	_view.data_table.set_cell_value(&"potion", &"price", 99)
	sword.set(&"price", 45)
	# What the inspector reports once the user has edited the property.
	_view._on_inspector_property_edited(&"price")
	sword.set(&"price", 30)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(45)
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(99)


@warning_ignore("unused_parameter")
func test_deleting_entries_removes_only_their_rows(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var registry := _new_registry([Fixtures.POTION_UID, Fixtures.ELIXIR_UID, Fixtures.SWORD_UID])
	_view.current_registry = registry
	_view.data_table.set_cell_value(&"elixir", &"price", 99)
	_view.data_table.set_selected_rows([&"potion", &"sword"])
	_view.delete_entries_confirmation_dialog.confirmed.emit()
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"elixir"])
	assert_that(_view.data_table.get_cell_value(&"elixir", &"price")).is_equal(99)
	assert_array(registry.get_all_uids()).is_equal([Fixtures.ELIXIR_UID])

	_view.current_registry = null
	RegistryCacheData.erase(registry)


@warning_ignore("unused_parameter")
func test_reopening_a_registry_restores_its_sort_and_filter(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.filter_column = &"kind"
	_view.data_table.filter_text = "consumable"
	_view.data_table.sort_column = &"price"
	_view.data_table.sort_ascending = false
	_view.reload_view()
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"elixir", &"potion"])

	_view.current_registry = null
	_view.current_registry = _shop
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"elixir", &"potion"])
	assert_str(_view.data_table.filter_text).is_equal("consumable")


@warning_ignore("unused_parameter")
func test_selecting_a_cell_inspects_its_entry(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	# The view inspects at most once every 30 frames.
	for _frame in 31:
		await get_tree().process_frame
	assert_object(EditorInterface.get_inspector().get_edited_object()).is_same(
		load(Fixtures.SWORD_UID),
	)


@warning_ignore("unused_parameter")
func test_inverting_the_selection_selects_the_other_rows(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.data_table.set_active_cell(&"sword", &"price")
	_view.do_edit_menu_action(RegistryTableView.EditMenuAction.INVERT_SELECTION)
	assert_array(_view.data_table.get_selected_rows()).is_equal([&"elixir", &"potion"])


@warning_ignore("unused_parameter")
func test_selecting_all_rows_then_none(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.do_edit_menu_action(RegistryTableView.EditMenuAction.SELECT_ALL)
	assert_array(_view.data_table.get_selected_rows()).is_equal([&"elixir", &"potion", &"sword"])
	_view.do_edit_menu_action(RegistryTableView.EditMenuAction.UNSELECT)
	assert_array(_view.data_table.get_selected_rows()).is_empty()


## Does what the table does once the user has edited the selected cells.
func _edit(rows: Array[StringName], column: StringName, new_value: Variant) -> void:
	var edits: Array[Dictionary] = []
	for row in rows:
		var edit := _view.data_table._new_edit(row, column)
		edit[&"new_value"] = new_value
		edits.append(edit)
	_view.data_table._edit_cells(edits)


## Does what the user does to give a value to the selected cells.
func _commit_in_active_cell(value: Variant) -> void:
	var table := _view.data_table
	assert_bool(table.edit_cell(table.get_active_row(), table.get_active_column())).is_true()
	table.get_column(table.get_active_column()).commit_edit(value)


func _click(row: StringName, column: StringName) -> void:
	var event := InputEventMouseButton.new()
	event.position = _view.data_table.get_cell_rect(row, column).get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	_view.data_table._gui_input(event)


func _get_toasts() -> Array[String]:
	var texts: Array[String] = []
	var toaster := EditorInterface.get_editor_toaster()
	for label: Label in toaster.find_children("*", "Label", true, false):
		texts.append(label.text)
	return texts


## Does what the user does to paste a text copied from another program in the selected cells.
func _paste(text: String, rows: Array[StringName], column: StringName) -> void:
	DataTable._set_clipboard(text)
	_view.data_table.set_active_cell(rows[0], column)
	_view.data_table.set_selected_rows(rows)
	_view.data_table.paste()


## Selects the cells of these rows, between two columns. The first one of them becomes active.
func _select_block(
	rows: Array[StringName],
	first_column: StringName,
	last_column: StringName,
) -> void:
	var columns := _view.data_table.get_displayed_columns()
	var event := InputEventKey.new()
	event.keycode = KEY_RIGHT
	event.shift_pressed = true
	event.pressed = true
	_view.data_table.grab_focus()
	_view.data_table.set_active_cell(rows[0], first_column)
	for _step in columns.find(last_column) - columns.find(first_column):
		_view.data_table._gui_input(event)
	_view.data_table.set_selected_rows(rows)


func _assert_clipboard_actions(
	row: StringName,
	column: StringName,
	enabled_for_one_cell: Array[bool],
	enabled_for_three_cells: Array[bool],
) -> void:
	_view.data_table.set_active_cell(row, column)
	_assert_clipboard_items(
		[tr("Cut Cell Value"), tr("Copy Cell Value"), tr("Paste to Cell")],
		enabled_for_one_cell,
	)
	_view.data_table.select_all()
	_assert_clipboard_items(_get_clipboard_texts(3), enabled_for_three_cells)


## The texts of the menu items that cut, copy and paste several cells.
func _get_clipboard_texts(cell_count: int) -> Array[String]:
	return [
		tr("Cut Cell Values (%s)") % cell_count,
		tr("Copy Cell Values (%s)") % cell_count,
		tr("Paste to Cells (%s)") % cell_count,
	]


func _assert_clipboard_items(texts: Array[String], enabled: Array[bool]) -> void:
	var menu := _view.edit_context_menu
	var actions: Array[EditMenuAction] = [
		EditMenuAction.CUT_CELL_VALUE,
		EditMenuAction.COPY_CELL_VALUE,
		EditMenuAction.PASTE_TO_CELL,
	]
	_view.toggle_edit_menu_items(menu)
	for idx in actions.size():
		var item_idx := menu.get_item_index(actions[idx])
		assert_str(menu.get_item_text(item_idx)).is_equal(texts[idx])
		assert_bool(menu.is_item_disabled(item_idx)).is_not_equal(enabled[idx])


## The history of the resources that have a file, and of those saved in them.
func _get_undo_redo() -> UndoRedo:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	return undo_redo.get_history_undo_redo(EditorUndoRedoManager.GLOBAL_HISTORY)


func _undo() -> void:
	_get_undo_redo().undo()


## The prices of the elixir, the potion and the sword.
func _get_prices() -> Array[int]:
	var prices: Array[int] = []
	for uid: String in [Fixtures.ELIXIR_UID, Fixtures.POTION_UID, Fixtures.SWORD_UID]:
		prices.append(load(uid).price)
	return prices


## A registry that RegistryIO can change, as it saves the registry on every change.
func _new_registry(uids: Array[StringName]) -> Registry:
	var registry := Fixtures.new_registry(
		create_temp_dir("registry_table_view").path_join("registry.tres"),
	)
	for uid in uids:
		RegistryIO.add_entry(registry, uid)
	return registry
