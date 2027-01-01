# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The sub-resource tree, next to the table it drives. It calls editor-only APIs, so these tests are
## skipped unless run inside the editor (see test/tools/run_tests_in_editor.gd).

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const RegistryTableView := Namespace.RegistryTableView
const SubresourceTree := Namespace.SubresourceTree
const RegistryIO := Namespace.RegistryIO
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _view: RegistryTableView
var _tree: SubresourceTree
var _dungeons: Registry


func before_test() -> void:
	if not Engine.is_editor_hint():
		return
	_dungeons = load(Fixtures.DUNGEONS_REGISTRY_PATH)
	# The view restores the level that the editor cache saved for the registry.
	RegistryCacheData.erase(_dungeons)
	_view = auto_free(Namespace.REGISTRY_TABLE_VIEW_SCENE.instantiate())
	add_child(_view)
	_tree = auto_free(SubresourceTree.new())
	add_child(_tree)
	_tree.registry_table_view = _view
	await _open(_dungeons)


func after_test() -> void:
	if not Engine.is_editor_hint():
		return
	# Leaving the registry saves its view state.
	await _open(null)
	RegistryCacheData.erase(_dungeons)
	clean_temp_dir()


@warning_ignore("unused_parameter")
func test_lists_the_properties_that_hold_subresources(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	assert_bool(_tree.visible).is_true()
	assert_bool(_tree.hide_root).is_true()
	assert_object(_tree.get_selected()).is_null()
	# The rooms of both dungeons, and the reward of the only one that has one.
	assert_array(_get_child_texts([])).contains(["Rooms (3)", "Reward (1)"])
	assert_array(_get_child_texts([])).not_contains(["Palette (2)", "Tags (1)"])


@warning_ignore("unused_parameter")
func test_is_hidden_without_subresources(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# The draft potion is the only one without stats.
	await _open(_new_registry([Fixtures.DRAFT_POTION_UID]))
	assert_bool(_tree.visible).is_false()
	await _open(_dungeons)
	assert_bool(_tree.visible).is_true()
	await _open(null)
	assert_bool(_tree.visible).is_false()


@warning_ignore("unused_parameter")
func test_leaves_its_place_to_the_list_when_hidden(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var split: VSplitContainer = auto_free(VSplitContainer.new())
	add_child(split)
	var list := ItemList.new()
	split.add_child(list)
	_tree.reparent(split)
	split.size = Vector2(200, 400)
	await get_tree().process_frame
	assert_float(list.size.y).is_less(400.0)
	await _open(_new_registry([Fixtures.DRAFT_POTION_UID]))
	await get_tree().process_frame
	assert_float(list.size.y).is_equal(400.0)
	await _open(_dungeons)
	await get_tree().process_frame
	assert_float(list.size.y).is_less(400.0)


@warning_ignore("unused_parameter")
func test_selecting_a_property_shows_its_subresources(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _select([&"rooms"])
	assert_array(_view.get_subresource_path()).is_equal([&"rooms"])
	assert_array(_view.data_table.get_displayed_rows()).is_equal(
		[&"crypt:0", &"crypt:1", &"tower:0"],
	)
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms"]))

	await _show_entries()
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"crypt", &"tower"])
	assert_object(_tree.get_selected()).is_null()


@warning_ignore("unused_parameter")
func test_expanding_a_property_lists_what_its_subresources_hold(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# Known before it is expanded, for its arrow to show.
	assert_bool(_find_item([&"rooms"]).collapsed).is_true()
	assert_array(_get_child_texts([&"rooms"])).is_equal(["Loot (3)", "Side Rooms (1)"])
	assert_array(_get_child_texts([&"rooms", &"loot"])).is_empty()

	await _set_collapsed([&"rooms"], false)
	assert_bool(_find_item([&"rooms"]).collapsed).is_false()
	# The potion of the hall and that of the vault are the same, in two rows of the table.
	assert_array(_get_child_texts([&"rooms", &"loot"])).is_equal(["Stats (2)"])
	assert_array(_view.get_subresource_path()).is_empty()

	await _open(null)
	await _open(_dungeons)
	assert_bool(_find_item([&"rooms"]).collapsed).is_false()


@warning_ignore("unused_parameter")
func test_collapsing_a_parent_of_the_level_shown_goes_back_to_it(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.show_subresource_path([&"rooms", &"loot"])
	await get_tree().process_frame
	await _set_collapsed([&"rooms"], true)
	assert_array(_view.get_subresource_path()).is_equal([&"rooms"])
	assert_bool(_find_item([&"rooms"]).collapsed).is_true()
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms"]))


@warning_ignore("unused_parameter")
func test_counts_are_never_trimmed(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# The column is as wide as the longest of them.
	var width := _tree.get_column_width(SubresourceTree.Column.COUNT)
	_find_item([&"rooms"]).set_text(SubresourceTree.Column.COUNT, "123456")
	assert_int(_tree.get_column_width(SubresourceTree.Column.COUNT)).is_greater(width)


@warning_ignore("unused_parameter")
func test_is_never_narrower_than_its_icons_and_counts(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_tree.size = Vector2.ZERO
	var width := _tree.size.x
	assert_float(width).is_greater_equal(
		_tree.get_column_width(SubresourceTree.Column.NAME)
		+ _tree.get_column_width(SubresourceTree.Column.COUNT)
	)
	# Deeper items are further to the right.
	await _set_collapsed([&"rooms"], false)
	_tree.update_minimum_size()
	assert_float(_tree.get_combined_minimum_size().x).is_greater(width)


@warning_ignore("unused_parameter")
func test_left_and_right_go_through_the_levels(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _select([&"rooms"])
	await _press(&"ui_right")
	assert_bool(_find_item([&"rooms"]).collapsed).is_false()
	await _press(&"ui_right")
	assert_array(_view.get_subresource_path()).is_equal([&"rooms", &"loot"])
	await _press(&"ui_left")
	assert_array(_view.get_subresource_path()).is_equal([&"rooms"])
	await _press(&"ui_left")
	assert_bool(_find_item([&"rooms"]).collapsed).is_true()
	# The root is hidden.
	await _press(&"ui_left")
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms"]))


@warning_ignore("unused_parameter")
func test_follows_the_level_opened_from_a_menu_or_the_breadcrumb(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	for property: StringName in [&"rooms", &"side_rooms"]:
		_view.do_column_menu_action(RegistryTableView.ColumnMenuAction.SUBRESOURCES_TABLE, property)
	await get_tree().process_frame
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms", &"side_rooms"]))
	assert_bool(_find_item([&"rooms"]).collapsed).is_false()

	_view._on_breadcrumb_crumb_pressed(1)
	await get_tree().process_frame
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms"]))


@warning_ignore("unused_parameter")
func test_scrolls_only_to_a_level_opened_from_elsewhere(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	# Not high enough to show all the items.
	_tree.size = Vector2(200, 40)
	await _select([&"rooms"])
	await _set_collapsed([&"rooms"], false)
	_tree.scroll_to_item(_find_item([&"reward"]))
	var scroll := _tree.get_scroll()
	assert_float(scroll.y).is_greater(0.0)

	# The selected item stays out of sight.
	await _set_collapsed([&"rooms", &"side_rooms"], false)
	assert_vector(_tree.get_scroll()).is_equal(scroll)

	_view.show_subresource_path([&"rooms", &"loot"])
	await get_tree().process_frame
	assert_float(_tree.get_scroll().y).is_less(scroll.y)


@warning_ignore("unused_parameter")
func test_shows_a_property_left_out_only_while_it_is_open(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.do_column_menu_action(RegistryTableView.ColumnMenuAction.SUBRESOURCES_TABLE, &"palette")
	await get_tree().process_frame
	assert_str(_get_text(_tree.get_selected())).is_equal("Palette (2)")
	await _show_entries()
	assert_object(_find_item([&"palette"])).is_null()


@warning_ignore("unused_parameter")
func test_resources_that_hold_each_other_do_not_loop(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var hall: YardTestRoom = (load(Fixtures.CRYPT_UID) as YardTestDungeon).rooms[0]
	var closet := hall.side_rooms[0]
	closet.side_rooms = [hall]
	_view.reload_view()
	await get_tree().process_frame
	var path: Array[StringName] = [&"rooms"]
	for _depth in 4:
		await _set_collapsed(path, false)
		path.append(&"side_rooms")
		assert_str(_get_text(_find_item(path))).is_equal("Side Rooms (1)")
	# Resources that hold each other are never freed.
	closet.side_rooms = []


@warning_ignore("unused_parameter")
func test_opens_a_property_whose_column_is_hidden(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	_view.set_column_disabled(&"rooms", true)
	await get_tree().process_frame
	await _select([&"rooms"])
	assert_array(_view.data_table.get_displayed_rows()).has_size(3)

	await _open(null)
	await _open(_dungeons)
	assert_array(_view.get_subresource_path()).is_equal([&"rooms"])
	assert_array(_view.data_table.get_displayed_rows()).has_size(3)


@warning_ignore("unused_parameter")
func test_reopening_a_registry_stops_at_the_last_property_that_still_exists(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var cache := RegistryCacheData.new(_dungeons)
	cache.subresource_path = [&"rooms", &"renamed_since", &"loot"]
	await _open(null)
	cache.save()
	await _open(_dungeons)
	assert_array(_view.get_subresource_path()).is_equal([&"rooms"])
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms"]))


@warning_ignore("unused_parameter")
func test_each_level_gets_back_its_sort_and_filter(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _select([&"rooms"])
	_view.data_table.filter_column = &"title"
	_view.data_table.filter_text = "a"
	_view.data_table.sort_column = &"title"
	_view.data_table.sort_ascending = false
	var rows: Array[StringName] = [&"crypt:1", &"crypt:0", &"tower:0"]
	assert_array(_view.data_table.get_displayed_rows()).is_equal(rows)

	await _select([&"reward"])
	assert_str(_view.data_table.filter_text).is_empty()
	assert_array(_view.data_table.get_displayed_rows()).is_equal([&"crypt"])
	await _select([&"rooms"])
	assert_array(_view.data_table.get_displayed_rows()).is_equal(rows)

	await _show_entries()
	await _open(null)
	await _open(_dungeons)
	await _select([&"rooms"])
	assert_str(_view.data_table.filter_text).is_equal("a")
	assert_array(_view.data_table.get_displayed_rows()).is_equal(rows)


@warning_ignore("unused_parameter")
func test_editing_a_property_updates_the_counts(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var tower: YardTestDungeon = load(Fixtures.TOWER_UID)
	var rooms := tower.rooms
	var more_rooms: Array[YardTestRoom] = [rooms[0], YardTestRoom.new()]
	_edit(&"tower", &"rooms", more_rooms)
	await get_tree().process_frame
	assert_array(_get_child_texts([])).contains(["Rooms (4)"])

	# Undone from another level.
	await _select([&"reward"])
	_undo(tower)
	await get_tree().process_frame
	assert_array(_get_child_texts([])).contains(["Rooms (3)"])


@warning_ignore("unused_parameter")
func test_appears_with_the_first_subresource(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _open(_new_registry([Fixtures.DRAFT_POTION_UID]))
	var stats := YardTestItem.ItemStats.new()
	_edit(&"draft_potion", &"stats", stats)
	await get_tree().process_frame
	assert_bool(_tree.visible).is_true()
	assert_array(_get_child_texts([])).is_equal(["Stats (1)"])

	_undo(load(Fixtures.DRAFT_POTION_UID))
	await get_tree().process_frame
	assert_bool(_tree.visible).is_false()


@warning_ignore("unused_parameter")
func test_lists_a_property_with_its_first_subresource(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _open(_new_registry([Fixtures.TOWER_UID]))
	assert_array(_get_child_texts([])).is_equal(["Rooms (1)"])
	_edit(&"tower", &"reward", load(Fixtures.POTION_UID))
	await get_tree().process_frame
	assert_array(_get_child_texts([])).is_equal(["Rooms (1)", "Reward (1)"])

	_undo(load(Fixtures.TOWER_UID))
	await get_tree().process_frame
	assert_array(_get_child_texts([])).is_equal(["Rooms (1)"])


@warning_ignore("unused_parameter")
func test_lists_what_a_new_subresource_holds(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var tower: YardTestDungeon = load(Fixtures.TOWER_UID)
	# The only reward so far, the shield, has no stats.
	assert_array(_get_child_texts([&"reward"])).is_empty()
	_edit(&"tower", &"reward", load(Fixtures.POTION_UID))
	await get_tree().process_frame
	assert_array(_get_child_texts([&"reward"])).is_equal(["Stats (1)"])
	_undo(tower)

	# No other room has this property.
	var shrine := YardTestShrine.new()
	shrine.offering = load(Fixtures.POTION_UID)
	var rooms: Array[YardTestRoom] = [shrine]
	_edit(&"tower", &"rooms", rooms)
	await get_tree().process_frame
	assert_array(_get_child_texts([&"rooms"])).contains(["Offering (1)"])
	_undo(tower)


@warning_ignore("unused_parameter")
func test_editing_the_property_shown_in_the_inspector_updates_the_rows(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _select([&"rooms"])
	var tower: YardTestDungeon = load(Fixtures.TOWER_UID)
	EditorInterface.inspect_object(tower)
	tower.rooms.append(YardTestRoom.new())
	# What the inspector reports once the user has edited the property.
	_view._on_inspector_property_edited(&"rooms")
	await get_tree().process_frame
	tower.rooms.remove_at(1)
	assert_array(_view.data_table.get_displayed_rows()).is_equal(
		[&"crypt:0", &"crypt:1", &"tower:0", &"tower:1"],
	)
	assert_str(_get_text(_tree.get_selected())).is_equal("Rooms (4)")


@warning_ignore("unused_parameter")
func test_deleting_an_entry_updates_the_counts(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _open(_new_registry([Fixtures.CRYPT_UID, Fixtures.TOWER_UID]))
	_view.data_table.set_selected_rows([&"crypt"])
	_view.delete_entries_confirmation_dialog.confirmed.emit()
	await get_tree().process_frame
	assert_array(_get_child_texts([])).is_equal(["Rooms (1)"])


@warning_ignore("unused_parameter")
func test_entries_stay_loaded_only_if_they_hold_subresources(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var crypt: WeakRef = weakref(load(Fixtures.CRYPT_UID))
	await _select([&"reward"])
	await _set_collapsed([&"rooms"], false)
	assert_bool(_is_loaded(crypt)).is_true()

	var registry := _new_registry([Fixtures.TRINKET_UID])
	var trinket: WeakRef = weakref(load(Fixtures.TRINKET_UID))
	await _open(registry)
	assert_bool(_is_loaded(crypt)).is_false()
	assert_bool(_is_loaded(trinket)).is_false()


@warning_ignore("unused_parameter")
func test_searches_under_collapsed_properties(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	assert_bool(_find_item([&"rooms"]).collapsed).is_true()
	await _search("sta")
	assert_array(_get_child_texts([])).is_equal(["Rooms (3)"])
	assert_array(_get_child_texts([&"rooms", &"loot"])).is_equal(["Stats (2)"])
	assert_bool(_find_item([&"rooms", &"loot"]).collapsed).is_false()

	await _search("")
	assert_bool(_find_item([&"rooms"]).collapsed).is_true()
	assert_array(_get_child_texts([])).contains(["Rooms (3)", "Reward (1)"])


@warning_ignore("unused_parameter")
func test_search_is_fuzzy(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _search("sdrms")
	assert_object(_find_item([&"rooms", &"side_rooms"])).is_not_null()
	assert_object(_find_item([&"reward"])).is_null()


@warning_ignore("unused_parameter")
func test_opening_a_search_result_keeps_it_visible_afterwards(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	await _search("side")
	await _select([&"rooms", &"side_rooms"])
	assert_array(_view.get_subresource_path()).is_equal([&"rooms", &"side_rooms"])
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms", &"side_rooms"]))
	await _search("")
	assert_object(_tree.get_selected()).is_same(_find_item([&"rooms", &"side_rooms"]))
	assert_bool(_find_item([&"rooms"]).collapsed).is_false()


@warning_ignore("unused_parameter")
func test_search_ends_with_resources_that_hold_each_other(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var hall: YardTestRoom = (load(Fixtures.CRYPT_UID) as YardTestDungeon).rooms[0]
	var closet := hall.side_rooms[0]
	closet.side_rooms = [hall]
	_view.reload_view()
	await _search("side")
	assert_object(_find_item([&"rooms", &"side_rooms", &"side_rooms"])).is_not_null()
	assert_object(_find_item([&"rooms", &"side_rooms", &"side_rooms", &"side_rooms"])).is_null()
	# Resources that hold each other are never freed.
	closet.side_rooms = []


# Items change on the next frame, once the click that selects one is over.
func _open(registry: Registry) -> void:
	_view.current_registry = registry
	await get_tree().process_frame


func _select(path: Array[StringName]) -> void:
	_find_item(path).select(0)
	await get_tree().process_frame


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_tree._gui_input(event)
	await get_tree().process_frame


func _search(text: String) -> void:
	_tree.filter_text = text
	await get_tree().process_frame


func _show_entries() -> void:
	_view.show_subresource_path([])
	await get_tree().process_frame


func _set_collapsed(path: Array[StringName], collapsed: bool) -> void:
	_find_item(path).collapsed = collapsed
	await get_tree().process_frame


func _find_item(path: Array[StringName]) -> TreeItem:
	var item := _tree.get_root()
	# The root has no path of its own.
	while item and not path.is_empty() and item.get_metadata(0) != path:
		item = item.get_next_in_tree()
	return item


func _get_child_texts(path: Array[StringName]) -> Array[String]:
	var texts: Array[String] = []
	for child: TreeItem in _find_item(path).get_children():
		texts.append(_get_text(child))
	return texts


func _get_text(item: TreeItem) -> String:
	var count := item.get_text(SubresourceTree.Column.COUNT)
	return "%s (%s)" % [item.get_text(SubresourceTree.Column.NAME), count]


# An assertion on the resource itself would keep it loaded until the next one.
func _is_loaded(res: WeakRef) -> bool:
	return res.get_ref() != null


func _new_registry(uids: Array[StringName]) -> Registry:
	var registry := Fixtures.new_registry(
		create_temp_dir("subresource_tree").path_join("registry.tres"),
	)
	for uid: StringName in uids:
		RegistryIO.add_entry(registry, uid)
	return registry


## Does what the table does once the user has edited a cell.
func _edit(row: StringName, column: StringName, new_value: Variant) -> void:
	var edit := _view.data_table._new_edit(row, column)
	edit[&"new_value"] = new_value
	_view.data_table._edit_cells([edit])


func _undo(res: Resource) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.get_history_undo_redo(undo_redo.get_object_history_id(res)).undo()
