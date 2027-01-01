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
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData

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
	# What the table emits once the user has edited the cell.
	_view.data_table.cell_edited.emit(&"sword", &"price", 30, 45)
	assert_int(sword.get(&"price")).is_equal(45)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(45)

	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.get_history_undo_redo(undo_redo.get_object_history_id(sword)).undo()
	assert_int(sword.get(&"price")).is_equal(30)
	assert_that(_view.data_table.get_cell_value(&"sword", &"price")).is_equal(30)


@warning_ignore("unused_parameter")
func test_editing_a_cell_updates_only_its_row(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var sword: Resource = load(Fixtures.SWORD_UID)
	# A price that the potion doesn't have: reloading the view would show its own again.
	_view.data_table.set_cell_value(&"potion", &"price", 99)
	_view.data_table.cell_edited.emit(&"sword", &"price", 30, 45)
	assert_that(_view.data_table.get_cell_value(&"potion", &"price")).is_equal(99)

	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.get_history_undo_redo(undo_redo.get_object_history_id(sword)).undo()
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
	_view.data_table.cell_edited.emit(&"potion", &"power", 3, 4)
	assert_array(changes).is_equal([4])

	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.get_history_undo_redo(undo_redo.get_object_history_id(stats)).undo()
	assert_array(changes).is_equal([4, 3])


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
	# RegistryIO saves the registry on every change.
	var registry := Fixtures.new_registry(
		create_temp_dir("registry_table_view").path_join("registry.tres"),
	)
	for uid: StringName in [Fixtures.POTION_UID, Fixtures.ELIXIR_UID, Fixtures.SWORD_UID]:
		RegistryIO.add_entry(registry, uid)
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
