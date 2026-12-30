# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends Container

# To be used for PopupMenus items (context menu or the "File" MenuButton)
enum FileMenuAction {
	NONE = -1,
	NEW = 0,
	OPEN = 1,
	REOPEN_CLOSED = 2,
	OPEN_RECENT = 3,
	CLOSE = 13,
	CLOSE_OTHER_TABS = 14,
	CLOSE_TABS_BELOW = 15,
	CLOSE_ALL = 16,
	COPY_PATH = 20,
	COPY_UID = 21,
	SHOW_IN_FILESYSTEM = 22,
	MOVE_UP = 30,
	MOVE_DOWN = 31,
	SORT = 32,
	CLEAR_RECENT = 40,
}
const ColumnMenuAction := RegistryTableView.ColumnMenuAction # Enum
const EditMenuAction := RegistryTableView.EditMenuAction # Enum

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const PluginCFG := Namespace.PluginCFG
const Compat := Namespace.Compat
const RegistryIO := Namespace.RegistryIO
const ClassUtils := Namespace.ClassUtils
const ShortcutUtils := Namespace.ShortcutUtils
const EditorStateData := Namespace.YardEditorCache.EditorStateData
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData
const RegistryTableView := Namespace.RegistryTableView
const NewRegistryDialog := Namespace.NewRegistryDialog
const RegistryItemList := Namespace.RegistryItemList
const SubresourceTree := Namespace.SubresourceTree
const AnyIcon := Namespace.AnyIcon
const YardFuzzySearch := Namespace.YardFuzzySearch
const YardLogger := Namespace.YardLogger
const EditorThemeUtils := Namespace.EditorThemeUtils
const UpdateManager := Namespace.UpdateManager
const UpdateInstallWindow := Namespace.UpdateInstallWindow
const FuzzySearchResult := YardFuzzySearch.FuzzySearchResult
const BUILTIN_RESOURCE_PROPERTIES: Array[StringName] = RegistryCacheData.BUILTIN_RESOURCE_PROPERTIES
const STRINGID_COLUMN := RegistryTableView.STRINGID_COLUMN
const UID_COLUMN := RegistryTableView.UID_COLUMN

const ACTION_SHORTCUTS: Dictionary[FileMenuAction, String] = {
	FileMenuAction.NEW: "new_registry",
	FileMenuAction.REOPEN_CLOSED: "reopen_closed_registry",
	FileMenuAction.CLOSE: "close_registry",
	FileMenuAction.MOVE_UP: "move_registry_up",
	FileMenuAction.MOVE_DOWN: "move_registry_down",
}

var _editor_state_data: EditorStateData
var _session_closed_uids: Array[String] = [] # Array[uid]
var _file_dialog: EditorFileDialog
var _current_registry_uid: String = ""
var _fuz := YardFuzzySearch.new()

@onready var file_menu_button: MenuButton = %FileMenuButton
@onready var edit_menu_button: MenuButton = %EditMenuButton
@onready var registry_buttons_v_separator: VSeparator = %RegistryButtonsVSeparator
@onready var columns_menu_button: MenuButton = %ColumnsMenuButton
@onready var registry_settings_button: Button = %RegistrySettingsButton
@onready var refresh_view_button: Button = %RefreshViewButton
@onready var reindex_button: Button = %ReindexButton
@onready var rescan_button: Button = %RescanButton
@onready var registry_name_container: HBoxContainer = %RegistryNameContainer
@onready var registry_name_left_spacer: Control = %RegistryNameLeftSpacer
@onready var registry_name_button: Button = %RegistryNameButton
@onready var registry_name_right_spacer: Control = %RegistryNameRightSpacer
@onready var registries_filter: LineEdit = %RegistriesFilter
@onready var registries_container: VBoxContainer = %RegistriesContainer
@onready var registries_split: HSplitContainer = %RegistriesSplit
@onready var registries_itemlist: RegistryItemList = %RegistriesItemList
@onready var subresources_split: VSplitContainer = %SubresourcesSplit
@onready var subresources_container: VBoxContainer = %SubresourcesContainer
@onready var subresource_tree: SubresourceTree = %SubresourceTree
@onready var registry_table_view: RegistryTableView = %RegistryTableView
@onready var registry_context_menu: PopupMenu = %RegistryContextMenu
@onready var new_registry_dialog: NewRegistryDialog = %NewRegistryDialog
@onready var read_me_window: AcceptDialog = $ReadMeWindow
@onready var version_button: Button = %VersionButton
@onready var update_manager: UpdateManager = %UpdateManager
@onready var update_install_window: UpdateInstallWindow = %UpdateInstallWindow


func _ready() -> void:
	if EditorThemeUtils.is_in_edited_scene(self):
		return

	_file_dialog = EditorFileDialog.new()
	_file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.title = tr("Open Registry")
	var filter := ", ".join(
		RegistryIO.REGISTRY_FILE_EXTENSIONS.map(
			func(e: String) -> String:
				return "*.%s" % e,
		),
	)
	_file_dialog.add_filter(filter, "Registries")
	_file_dialog.file_selected.connect(_on_file_dialog_action)
	add_child(_file_dialog)

	_toggle_visibility_topbar_buttons()
	_setup_shortcuts()

	file_menu_button.get_popup().id_pressed.connect(_on_file_menu_id_pressed)
	edit_menu_button.get_popup().id_pressed.connect(_on_edit_menu_id_pressed)
	columns_menu_button.get_popup().id_pressed.connect(_on_columns_menu_id_pressed)
	columns_menu_button.get_popup().window_input.connect(_on_columns_menu_window_input)
	columns_menu_button.get_popup().hide_on_checkable_item_selection = false
	registries_split.drag_ended.connect(_on_registries_split_drag_ended)
	subresources_split.drag_ended.connect(_on_subresources_split_drag_ended)
	subresource_tree.registry_table_view = registry_table_view
	registry_table_view.subresource_tree_changed.connect(_on_subresource_tree_changed)
	registry_table_view.footer.registry_panel_toggled.connect(_on_footer_registry_panel_toggled)
	registry_table_view.registry_changed.connect(_on_registry_table_view_registry_changed)
	new_registry_dialog.settings_saved.connect(_on_new_registry_dialog_settings_saved)
	version_button.pressed.connect(_on_version_button_pressed)
	registries_itemlist.set_drag_forwarding(
		_drag_from_registries_itemlist,
		_can_drop_on_registries_itemlist,
		_drop_on_registries_itemlist,
	)
	registries_itemlist.gui_input.connect(_on_registries_itemlist_gui_input)
	registry_name_button.pressed.connect(registries_itemlist.ensure_current_is_visible)
	registry_name_button.theme_changed.connect(_update_registry_name_button_ratio)
	registry_name_container.item_rect_changed.connect(_update_registry_name_button_ratio)

	update_manager.update_check_completed.connect(_on_update_manager_update_check_completed)
	update_manager.download_completed.connect(update_install_window.set_download_result)
	update_install_window.install_requested.connect(update_manager.request_update_download)
	update_install_window.refresh_requested.connect(update_manager.request_update_check)
	EditorInterface.get_resource_filesystem().resources_reimported.connect(_on_resources_reimported)
	version_button.text = update_manager.get_current_version()
	update_manager.request_update_check()

	if Compat.is_engine_version_equal_or_newer(4, 7):
		columns_menu_button.get_popup().set(&"search_bar_enabled", true)
		columns_menu_button.get_popup().set(&"search_bar_min_item_count", 35)

	# Fuzzy Search settings
	_fuz.max_results = 20
	_fuz.max_misses = 2
	_fuz.allow_subsequences = true
	_fuz.start_offset = 0

	var fixed_size := get_theme_constant("class_icon_size", "Editor")
	registries_itemlist.fixed_icon_size = Vector2i(fixed_size, fixed_size)

	_editor_state_data = EditorStateData.load_or_default()
	var editor_scale := EditorInterface.get_editor_scale()
	var saved_split_offset := _editor_state_data.registries_split_offset
	if saved_split_offset >= 0:
		registries_split.split_offset = roundi(saved_split_offset * editor_scale)
	subresources_split.split_offset = roundi(
		_editor_state_data.subresources_split_offset * editor_scale
	)
	if _editor_state_data.opened_registries.size() > 0:
		var uid_to_select := _editor_state_data.current_registry_uid
		if not _editor_state_data.opened_registries.has(uid_to_select):
			uid_to_select = _editor_state_data.opened_registries.keys()[0]
		select_registry(uid_to_select)
	_update_registries_itemlist()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey:
		# runs prior to shortcut handling
		_toggle_registry_context_menu_items()
		_toggle_file_menu_items()
		_toggle_edit_menu_items()


func _shortcut_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return

	if is_visible_in_tree() and registry_context_menu.activate_item_by_event(event):
		get_viewport().set_input_as_handled()


## Open a registry from the filesystem and add it to the list of opened ones
func open_registry(registry: Registry) -> void:
	var filepath := registry.resource_path
	var uid := Compat.path_to_uid(filepath)

	if uid not in _editor_state_data.opened_registries:
		_editor_state_data.opened_registries[uid] = registry
		_editor_state_data = _editor_state_data.save_and_reload()

	if not _editor_state_data.opened_registries.has(uid):
		YardLogger.error("UID '%s' could not be added to the cache. It must be invalid." % uid)
		return

	_update_registries_itemlist()
	_editor_state_data.add_recent(registry)
	select_registry(uid)


## Close a registry, which removes it from the registry list and from memory
func close_registry(uid: String) -> void:
	assert(_editor_state_data.opened_registries.has(uid))
	_editor_state_data.opened_registries.erase(uid)
	_editor_state_data = _editor_state_data.save_and_reload()

	# TODO: save accept dialog if unsaved changes to resource
	if _editor_state_data.opened_registries.is_empty():
		unselect_registry()
	elif _current_registry_uid == uid:
		select_registry(_editor_state_data.opened_registries.keys()[0])

	registry_table_view.footer.clear_add_entry_cache(uid)
	_session_closed_uids.append(uid)
	_update_registries_itemlist()


func close_all() -> void:
	var safe_iter: Array[String] = _editor_state_data.opened_registries.keys()
	safe_iter.reverse()
	for uid: String in safe_iter:
		close_registry(uid)


## Select a registry on the list and view its content on the right
## UID is supposed to be valid
func select_registry(uid: String, inspect: bool = true) -> void:
	var current_selection := registries_itemlist.get_selected_items()
	var target_already_selected := false

	for idx in current_selection:
		if registries_itemlist.get_item_metadata(idx) == uid:
			target_already_selected = true

	if not target_already_selected:
		for idx in registries_itemlist.item_count:
			if registries_itemlist.get_item_metadata(idx) == uid:
				registries_itemlist.select(idx)
				break

	_current_registry_uid = uid
	_editor_state_data.set_current_registry_uid(uid)

	var registry: Registry = _editor_state_data.opened_registries[uid]
	if inspect:
		_inspect_registry(registry)

	if RegistryIO.get_registry_settings(registry).has_any_scan_directory():
		RegistryIO.sync_from_scan_directories(registry)

	registry_table_view.current_registry = registry
	_toggle_visibility_topbar_buttons()
	_toggle_file_menu_items()
	_toggle_registry_context_menu_items()
	_update_registries_itemlist()


func _inspect_registry(registry: Registry) -> void:
	if EditorInterface.get_inspector().get_edited_object() != registry:
		EditorInterface.inspect_object(registry, "", true)


func unselect_registry() -> void:
	_current_registry_uid = ""
	_editor_state_data.set_current_registry_uid("")
	registry_table_view.current_registry = null
	_toggle_visibility_topbar_buttons()
	registries_itemlist.deselect_all()


func is_any_registry_selected() -> bool:
	return not _current_registry_uid.is_empty()


func get_known_registries_uids() -> PackedStringArray:
	var uids := _editor_state_data.opened_registries.keys()
	uids.append_array(_editor_state_data.recent_registry_uids)

	var unique_uids: Dictionary[String, bool] = { }
	for uid: String in uids:
		unique_uids[uid] = true # deduplicate

	return PackedStringArray(unique_uids.keys())


func rescan_known_registries() -> void:
	for uid: String in get_known_registries_uids():
		if RegistryIO.is_uid_valid(uid):
			var registry: Registry = load(uid)
			if RegistryIO.get_registry_settings(registry).has_any_scan_directory():
				RegistryIO.sync_from_scan_directories(registry)


func reindex_known_registries() -> void:
	for uid: String in get_known_registries_uids():
		if RegistryIO.is_uid_valid(uid):
			var registry: Registry = load(uid)
			if RegistryIO.get_registry_settings(registry).indexed_props:
				RegistryIO.rebuild_property_index(registry)


func _setup_shortcuts() -> void:
	var file_menu := file_menu_button.get_popup()
	var action_shortcuts := ACTION_SHORTCUTS
	var edit_action_shortcuts := RegistryTableView.ACTION_SHORTCUTS
	for action: FileMenuAction in action_shortcuts:
		var action_string: String = action_shortcuts.get(action, "")
		var shortcut := ShortcutUtils.get_action_shortcut(action_string)
		if shortcut and shortcut.has_valid_event():
			if file_menu.get_item_index(action) != -1:
				file_menu.set_item_shortcut(file_menu.get_item_index(action), shortcut)
			if registry_context_menu.get_item_index(action) != -1:
				registry_context_menu.set_item_shortcut(
					registry_context_menu.get_item_index(action),
					shortcut,
				)

	var edit_menu := edit_menu_button.get_popup()
	for action: EditMenuAction in edit_action_shortcuts:
		if edit_menu.get_item_index(action) != -1:
			var action_string: String = edit_action_shortcuts.get(action, "")
			var shortcut := ShortcutUtils.get_action_shortcut(action_string)
			if shortcut and shortcut.has_valid_event():
				edit_menu.set_item_shortcut(edit_menu.get_item_index(action), shortcut)


## Returns the index in the ItemList of the specified registry (by uid)
## -1 if not found
func _get_registry_list_index(uid: String) -> int:
	for idx in registries_itemlist.item_count:
		if registries_itemlist.get_item_metadata(idx) == uid:
			return idx
	return -1


## Update the ItemList of opened registries based on the filter,
## disambiguating duplicate names by prepending parent folders (mimicking the Script list).
func _update_registries_itemlist() -> void:
	registries_itemlist.set_block_signals(true)
	registries_itemlist.clear()
	var current_display_name := ""

	if not _editor_state_data.opened_registries.is_empty():
		_editor_state_data = _editor_state_data.save_and_reload()
		var all_uids: Array[String] = _editor_state_data.opened_registries.keys()
		var display_name_by_uid := _build_registry_display_names(all_uids)
		for uid in _get_uids_to_show(all_uids, display_name_by_uid):
			_add_registry_to_itemlist(uid, display_name_by_uid[uid])
		if _current_registry_uid:
			_restore_selection(_current_registry_uid)
			current_display_name = display_name_by_uid.get(_current_registry_uid, "")

	registries_itemlist.set_block_signals(false)
	var entry_counts: Dictionary[String, int] = { }
	for uid: String in _editor_state_data.opened_registries:
		entry_counts[uid] = _editor_state_data.opened_registries[uid].size()
	registries_itemlist.entry_counts = entry_counts
	registry_name_button.text = current_display_name
	registry_name_button.visible = not current_display_name.is_empty()
	_update_registry_name_button_ratio()


## Centers the registry name button at the width of its text, trimming the text only when
## the toolbar is too narrow. Same layout as the script name in Godot's script editor.
func _update_registry_name_button_ratio() -> void:
	var total_width := registry_name_container.size.x
	if total_width <= 0:
		return

	var font := registry_name_button.get_theme_font(&"font")
	var font_size := registry_name_button.get_theme_font_size(&"font_size")
	var normal_style := registry_name_button.get_theme_stylebox(&"normal")
	var name_width := (
		font.get_string_size(registry_name_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		+ normal_style.get_content_margin(SIDE_LEFT)
		+ normal_style.get_content_margin(SIDE_RIGHT)
	)
	# A few extra pixels avoid trimming a text that just fits.
	var name_ratio := minf(1.0, (name_width + 4) / total_width)
	registry_name_button.size_flags_stretch_ratio = name_ratio
	registry_name_left_spacer.size_flags_stretch_ratio = (1.0 - name_ratio) / 2
	registry_name_right_spacer.size_flags_stretch_ratio = (1.0 - name_ratio) / 2


# Fuzzy match on display names (mimicking the Godot script list).
# To match on full paths instead: replace display_name_by_uid[uid] with the resource_path.
func _get_uids_to_show(all_uids: Array[String], display_name_by_uid: Dictionary) -> Array[String]:
	var filter_text := registries_filter.text.strip_edges()
	if filter_text.is_empty():
		return all_uids

	_fuz.set_query(filter_text)
	var targets := PackedStringArray(
		all_uids.map(
			func(uid: String) -> String:
				return display_name_by_uid[uid],
		)
	)
	var fuzzy_results: Array[FuzzySearchResult] = []
	_fuz.search_all(targets, fuzzy_results)
	var result: Array[String] = []
	for r: FuzzySearchResult in fuzzy_results:
		result.append(all_uids[r.original_index])
	return result


func _add_registry_to_itemlist(uid: String, display_name: String) -> int:
	var registry: Registry = _editor_state_data.opened_registries[uid]
	var idx := registries_itemlist.add_item(
		display_name,
		_resolve_registry_itemlist_icon(registry),
		true,
	)
	registries_itemlist.set_item_tooltip(idx, registry.resource_path)
	registries_itemlist.set_item_metadata(idx, uid)
	return idx


func _resolve_registry_itemlist_icon(registry: Registry) -> Texture2D:
	var settings := RegistryIO.get_registry_settings(registry)

	if settings.has_any_class_restriction():
		var all_class_restrictions := settings.get_all_class_restrictions()
		var only_class_restriction := all_class_restrictions[0] if all_class_restrictions.size() == 1 else &""

		if only_class_restriction:
			if RegistryIO.is_quoted_string(only_class_restriction):
				var path := only_class_restriction.substr(1, only_class_restriction.length() - 2)
				return AnyIcon.get_script_icon(ResourceLoader.load(path))
			else:
				var icon := AnyIcon.get_class_icon(only_class_restriction, &"Resource")
				if icon:
					return icon

	var custom_icon := AnyIcon.get_variant_icon(registry, &"Resource")
	var registry_icon := AnyIcon.get_class_icon(&"Registry")
	if custom_icon and custom_icon != registry_icon:
		return custom_icon

	return registry_icon


func _restore_selection(uid: String) -> void:
	for i in range(registries_itemlist.item_count):
		if str(registries_itemlist.get_item_metadata(i)) == uid:
			registries_itemlist.select(i)
			return


func _toggle_visibility_topbar_buttons() -> void:
	var has_registry := registry_table_view.current_registry != null
	var registry_settings := (
		RegistryIO.get_registry_settings(registry_table_view.current_registry)
		if has_registry
		else null
	)

	for control: Control in [
		registry_buttons_v_separator,
		registry_settings_button,
		columns_menu_button,
	]:
		control.visible = has_registry

	rescan_button.visible = has_registry and registry_settings.has_any_scan_directory()

	# DISABLED FOR GOOD. TODO: remove and clean up.
	refresh_view_button.visible = false #has_registry
	reindex_button.visible = false #has_registry # Reindexing is now done on project run / export.
	reindex_button.disabled = true #not has_registry or registry_table_view.current_registry.get_indexed_properties().is_empty()


## Returns uid -> display name, showing basename and prepending parent folders to disambiguate duplicates.
func _build_registry_display_names(uids: Array[String]) -> Dictionary:
	var parts_by_uid: Dictionary = { }
	var groups: Dictionary = { } # basename -> Array[String] of uids
	var result: Dictionary = { }

	for uid in uids:
		var path: String = _editor_state_data.opened_registries[uid].resource_path
		var parts := path.trim_prefix("res://").split("/", false)
		parts_by_uid[uid] = parts
		groups.get_or_add(parts[-1], []).append(uid)

	for base: String in groups:
		var group: Array = groups[base]
		if group.size() == 1:
			result[group[0]] = base
			continue

		var max_depth: int = group \
				.map(
			func(uid: String) -> int:
				return parts_by_uid[uid].size(),
		) \
				.max()
		var found_unique := false
		for level in range(1, max_depth):
			var seen: Dictionary = { }
			for uid: String in group:
				var parts: Array = parts_by_uid[uid]
				var label := "/".join(parts.slice(parts.size() - min(parts.size(), 1 + level)))
				result[uid] = label
				seen[label] = seen.get(label, 0) + 1
			if seen.values().max() == 1:
				found_unique = true
				break

		if not found_unique:
			for uid: String in group:
				result[uid] = "/".join(parts_by_uid[uid])

	return result


func _toggle_file_menu_items() -> void:
	var file_menu := file_menu_button.get_popup()
	_toggle_generic_file_menu_items(file_menu)

	file_menu.set_item_disabled(
		file_menu.get_item_index(FileMenuAction.REOPEN_CLOSED),
		_session_closed_uids.is_empty(),
	)


func _toggle_registry_context_menu_items() -> void:
	_toggle_generic_file_menu_items(registry_context_menu)


func _toggle_generic_file_menu_items(menu: PopupMenu) -> void:
	var no_registry := !is_any_registry_selected()
	for action: FileMenuAction in [
		FileMenuAction.COPY_PATH,
		FileMenuAction.COPY_UID,
		FileMenuAction.SHOW_IN_FILESYSTEM,
		FileMenuAction.CLOSE,
	]:
		menu.set_item_disabled(menu.get_item_index(action), no_registry)

	var idx := _get_registry_list_index(_current_registry_uid)
	var count := registries_itemlist.item_count
	menu.set_item_disabled(menu.get_item_index(FileMenuAction.MOVE_UP), idx == 0)
	menu.set_item_disabled(menu.get_item_index(FileMenuAction.MOVE_DOWN), idx == count - 1)
	menu.set_item_disabled(menu.get_item_index(FileMenuAction.CLOSE_TABS_BELOW), idx == count - 1)
	menu.set_item_disabled(menu.get_item_index(FileMenuAction.CLOSE_OTHER_TABS), count <= 1)
	menu.set_item_disabled(menu.get_item_index(FileMenuAction.CLOSE_ALL), count == 0)


func _toggle_edit_menu_items() -> void:
	var edit_menu := edit_menu_button.get_popup()
	if not registry_table_view.current_registry:
		for idx in edit_menu.item_count:
			edit_menu.set_item_disabled(idx, true)
		return

	registry_table_view.toggle_edit_menu_items(edit_menu)


func _populate_open_recent_submenu() -> void:
	var file_menu := file_menu_button.get_popup()
	var open_recent_idx := file_menu.get_item_index(FileMenuAction.OPEN_RECENT)

	var submenu := file_menu.get_item_submenu_node(open_recent_idx)
	if submenu:
		submenu.clear()
	else:
		submenu = PopupMenu.new()
		submenu.id_pressed.connect(_on_open_recent_submenu_id_pressed.bind(submenu))
		file_menu.set_item_submenu_node(open_recent_idx, submenu)

	for uid in _editor_state_data.recent_registry_uids:
		if ResourceUID.has_id(ResourceUID.text_to_id(uid)):
			submenu.add_item(Compat.uid_to_path(uid))
			submenu.set_item_metadata(submenu.item_count - 1, uid)
	submenu.add_separator()
	submenu.add_item(tr("Clear Recent Registries"), FileMenuAction.CLEAR_RECENT)
	submenu.set_item_disabled(
		submenu.get_item_index(FileMenuAction.CLEAR_RECENT),
		submenu.get_item_count() == 2,
	) # only the "Clear" item


func _populate_columns_popup_menu() -> void:
	var popup := columns_menu_button.get_popup()
	popup.clear(true)
	if not registry_table_view.current_registry:
		popup.add_separator("Select a registry first")
		return

	_add_check_item(
		popup,
		tr("Show Parent Properties First"),
		tr(
			"Reorder columns so parent class properties appear before subclass ones."
			+ "\nBy default, columns follow the inspector order (subclass properties first).",
		),
		registry_table_view.current_cache_data.parent_props_first,
	)

	popup.add_separator(tr("ID Columns"))
	_add_column_submenu_item(popup, STRINGID_COLUMN, tr("String ID"), { })
	if not registry_table_view.is_in_subresource_view():
		_add_column_submenu_item(popup, UID_COLUMN, tr("UID"), { })

	var columns_info := registry_table_view.properties_column_info
	if not columns_info:
		return

	for prop: Dictionary in columns_info:
		var prop_name: StringName = prop[&"name"]
		if ClassUtils.is_class_property(prop):
			if prop_name not in [&"Resource", &"RefCounted"]:
				var class_str: String = ClassUtils.get_class_name_or_path_from_prop(prop)
				var separator_label := class_str.get_file() if class_str.begins_with("res://") else class_str
				popup.add_separator(separator_label)
				if Compat.is_engine_version_equal_or_newer(4, 5):
					popup.set_item_auto_translate_mode(
						popup.item_count - 1,
						AUTO_TRANSLATE_MODE_DISABLED,
					)
		elif prop_name not in BUILTIN_RESOURCE_PROPERTIES:
			_add_column_submenu_item(popup, prop_name, prop_name.capitalize(), prop)

	popup.add_separator("Resource/RefCounted")
	for prop: Dictionary in columns_info:
		if prop[&"name"] in BUILTIN_RESOURCE_PROPERTIES:
			_add_column_submenu_item(popup, prop[&"name"], String(prop[&"name"]).capitalize(), prop)


func _add_check_item(popup: PopupMenu, label: String, tooltip: String, checked: bool) -> void:
	popup.add_check_item(label)
	var idx := popup.item_count - 1
	popup.set_item_tooltip(idx, tooltip)
	popup.set_item_checked(idx, checked)


func _add_column_submenu_item(
	popup: PopupMenu,
	identifier: StringName,
	label: String,
	prop: Dictionary = { },
) -> void:
	popup.add_check_item(label)
	var idx := popup.item_count - 1
	popup.set_item_submenu_node(idx, _build_column_submenu(identifier))
	popup.set_item_checked(idx, not registry_table_view.is_column_disabled(identifier))
	popup.set_item_metadata(idx, identifier)
	if not prop.is_empty():
		if Compat.is_engine_version_equal_or_newer(4, 5):
			popup.set_item_auto_translate_mode(idx, AUTO_TRANSLATE_MODE_DISABLED)
		popup.set_item_icon(idx, AnyIcon.get_property_icon_from_dict(prop))


func _build_column_submenu(identifier: StringName) -> PopupMenu:
	var submenu := PopupMenu.new()
	submenu.hide_on_checkable_item_selection = false
	submenu.add_check_item(tr("Frozen"), ColumnMenuAction.FROZEN)
	registry_table_view.update_column_menu_items(submenu, identifier)
	submenu.id_pressed.connect(_on_column_submenu_id_pressed.bind(identifier, submenu))
	return submenu


func _do_file_menu_action(action_id: int) -> void:
	match action_id:
		FileMenuAction.NEW:
			new_registry_dialog.popup_with_state(
				new_registry_dialog.RegistryDialogState.NEW_REGISTRY,
			)
		FileMenuAction.OPEN:
			_file_dialog.popup_file_dialog()
		FileMenuAction.REOPEN_CLOSED:
			for idx in range(_session_closed_uids.size() - 1, -1, -1):
				var uid := _session_closed_uids[idx]
				if RegistryIO.is_uid_valid(uid):
					_session_closed_uids.remove_at(idx)
					open_registry(load(uid))
					return
				_session_closed_uids.remove_at(idx)
			YardLogger.warn(tr("None of the closed resources exist anymore"))
		FileMenuAction.CLOSE:
			close_registry(_current_registry_uid)
		FileMenuAction.CLOSE_OTHER_TABS:
			_close_other_tabs(_current_registry_uid)
		FileMenuAction.CLOSE_TABS_BELOW:
			_close_tabs_below(_current_registry_uid)
		FileMenuAction.CLOSE_ALL:
			close_all()
		FileMenuAction.COPY_PATH:
			var path := Compat.uid_to_path(_current_registry_uid)
			if path:
				DisplayServer.clipboard_set(path)
		FileMenuAction.COPY_UID:
			DisplayServer.clipboard_set(_current_registry_uid)
		FileMenuAction.SHOW_IN_FILESYSTEM:
			_show_in_filesystem(_current_registry_uid)
		FileMenuAction.MOVE_UP:
			_move_opened_registry_by_offset(_current_registry_uid, -1)
			_update_registries_itemlist()
		FileMenuAction.MOVE_DOWN:
			_move_opened_registry_by_offset(_current_registry_uid, +1)
			_update_registries_itemlist()
		FileMenuAction.SORT:
			_sort_opened_registries_by_filename()
			_update_registries_itemlist()


func _move_opened_registry_by_offset(uid: String, offset: int) -> void:
	var keys: Array[String] = _editor_state_data.opened_registries.keys()
	var current_index := keys.find(uid)
	var new_index := current_index + offset
	if current_index == -1 or new_index < 0 or new_index >= keys.size():
		return

	_move_opened_registry(uid, new_index)


func _move_opened_registry(uid: String, new_index: int) -> void:
	var keys: Array[String] = _editor_state_data.opened_registries.keys()
	var current_index := keys.find(uid)
	if current_index == -1 or current_index == new_index:
		return

	keys.erase(uid)
	keys.insert(new_index, uid)

	var reordered: Dictionary[String, Registry] = { }
	for k in keys:
		reordered[k] = _editor_state_data.opened_registries[k]
	_editor_state_data.opened_registries = reordered
	_editor_state_data = _editor_state_data.save_and_reload()


func _sort_opened_registries_by_filename() -> void:
	var keys: Array[String] = _editor_state_data.opened_registries.keys()
	var sorted: Dictionary[String, Registry] = { }
	keys.sort_custom(
		func(a: String, b: String) -> bool:
			var filename_a := _editor_state_data \
					.opened_registries[a] \
					.resource_path \
					.get_file() \
					.to_lower()
			var filename_b := _editor_state_data \
					.opened_registries[b] \
					.resource_path \
					.get_file() \
					.to_lower()
			return filename_a < filename_b,
	)
	for uid in keys:
		sorted[uid] = _editor_state_data.opened_registries[uid]
	_editor_state_data.opened_registries = sorted
	_editor_state_data = _editor_state_data.save_and_reload()


func _close_other_tabs(uid: String) -> void:
	var other_uids := _editor_state_data.opened_registries.keys()
	other_uids.erase(uid)
	other_uids.reverse()
	for o_uid: String in other_uids:
		close_registry(o_uid)


func _close_tabs_below(uid: String) -> void:
	var idx := _get_registry_list_index(uid)
	var tabs_below_uids := []
	for i in registries_itemlist.item_count:
		if i <= idx:
			continue
		tabs_below_uids.append(registries_itemlist.get_item_metadata(i))

	tabs_below_uids.reverse()
	for below_uid: String in tabs_below_uids:
		close_registry(below_uid)


func _show_in_filesystem(uid: String) -> void:
	var path := Compat.uid_to_path(uid)
	var fs := EditorInterface.get_file_system_dock()
	fs.navigate_to_path(path)


func _drag_from_registries_itemlist(at_position: Vector2) -> Variant:
	var idx := registries_itemlist.get_item_at_position(at_position, true)
	if idx == -1:
		return null
	var uid: String = registries_itemlist.get_item_metadata(idx)
	var registry: Registry = _editor_state_data.opened_registries.get(uid)
	if not registry:
		return null

	var preview := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = registries_itemlist.get_item_icon(idx)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = registries_itemlist.fixed_icon_size
	preview.add_child(icon)
	var label := Label.new()
	label.text = registries_itemlist.get_item_text(idx)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	preview.add_child(label)
	set_drag_preview(preview)

	# Same payload as a resource dragged from the inspector (EditorNode::drag_resource()),
	# so resource pickers accept it. "from" tells our own drop handler to reorder the list.
	return { "type": "resource", "resource": registry, "from": registries_itemlist }


func _can_drop_on_registries_itemlist(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false

	if _is_dragged_from_registries_itemlist(data):
		return true

	var drop_type: StringName = data.get(&"type", &"")
	if drop_type != &"files" and drop_type != &"resource":
		return false

	var registries := _extract_registries_from_drop(data, drop_type)
	return registries.size() > 0


func _drop_on_registries_itemlist(at_position: Vector2, data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return

	if _is_dragged_from_registries_itemlist(data):
		# The dragged registry takes the place of the one it is dropped on.
		var target_idx := -1
		if at_position == Vector2(INF, INF): # Dropped without a mouse, e.g. from the keyboard
			var selected_items := registries_itemlist.get_selected_items()
			if not selected_items.is_empty():
				target_idx = selected_items[0]
		else:
			target_idx = registries_itemlist.get_item_at_position(at_position)
		if target_idx == -1:
			return
		var registry: Registry = data.get(&"resource")
		var target_uid: String = registries_itemlist.get_item_metadata(target_idx)
		var keys: Array[String] = _editor_state_data.opened_registries.keys()
		_move_opened_registry(Compat.path_to_uid(registry.resource_path), keys.find(target_uid))
		_update_registries_itemlist()
		return

	var drop_type: StringName = data.get(&"type", &"")
	for registry in _extract_registries_from_drop(data, drop_type):
		open_registry(registry)


func _is_dragged_from_registries_itemlist(data: Dictionary) -> bool:
	return is_same(data.get(&"from"), registries_itemlist)


func _extract_registries_from_drop(data: Dictionary, drop_type: StringName) -> Array[Registry]:
	var registries: Array[Registry] = []

	if drop_type == &"files":
		# Godot editor "files" payload generally carries an Array of paths in `files`
		var files: Array = data.get(&"files", [])
		for path: Variant in files:
			if typeof(path) != TYPE_STRING:
				continue
			var res := load(path)
			if res is Registry:
				registries.append(res)

	elif drop_type == &"resource":
		var res: Variant = data.get(&"resource", null)
		if res is Registry:
			registries.append(res)

	return registries


func _on_registries_filter_text_changed(_new_text: String) -> void:
	_update_registries_itemlist()


func _on_subresources_filter_text_changed(new_text: String) -> void:
	subresource_tree.filter_text = new_text


func _on_subresource_tree_changed() -> void:
	subresources_container.visible = not registry_table_view.subresource_tree.is_empty()


func _on_registries_list_item_selected(idx: int) -> void:
	var selection_uid: String = registries_itemlist.get_item_metadata(idx)
	if selection_uid == _current_registry_uid and registry_table_view.is_in_subresource_view():
		# The sub-resource tree has no item for the entries: this one goes back to them.
		registry_table_view.show_subresource_path([])
		return

	# A mouse press may start a drag, so the registry is inspected on release instead.
	select_registry(selection_uid, not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


func _on_registries_itemlist_gui_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	if mouse_button and mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
		var is_over_item := registries_itemlist.get_item_at_position(mouse_button.position, true) != -1
		if is_any_registry_selected() and is_over_item:
			_inspect_registry(_editor_state_data.opened_registries[_current_registry_uid])


func _on_registries_list_item_clicked(idx: int, _at: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_RIGHT:
		return

	var clicked_registry_uid := str(registries_itemlist.get_item_metadata(idx))
	select_registry(clicked_registry_uid)

	var pos := DisplayServer.mouse_get_position()
	registry_context_menu.popup(Rect2i(Vector2i(pos), Vector2i.ZERO))


func _on_file_menu_button_about_to_popup() -> void:
	_toggle_file_menu_items()
	_populate_open_recent_submenu()


func _on_edit_menu_button_about_to_popup() -> void:
	_toggle_edit_menu_items()


func _on_registry_context_menu_about_to_popup() -> void:
	_toggle_registry_context_menu_items()


func _on_file_menu_id_pressed(id: int) -> void:
	_do_file_menu_action(id)


func _on_open_recent_submenu_id_pressed(id: int, submenu: PopupMenu) -> void:
	if id == FileMenuAction.CLEAR_RECENT:
		_editor_state_data.clear_recent()
		return
	var uid: String = submenu.get_item_metadata(submenu.get_item_index(id))
	if RegistryIO.is_uid_valid(uid):
		if _editor_state_data.opened_registries.has(uid):
			select_registry(uid)
		else:
			open_registry(load(uid))


func _on_edit_menu_id_pressed(id: int) -> void:
	registry_table_view.do_edit_menu_action(id)


func _on_registry_context_menu_id_pressed(id: int) -> void:
	_do_file_menu_action(id)


# Required because PopupMenu.id_pressed/index_pressed is not emitted when pressing a submenu item,
# since the input is already consumed to open the submenu.
func _on_columns_menu_window_input(event: InputEvent) -> void:
	var is_left_click: bool = (
		event is InputEventMouseButton
		and event.button_mask & MouseButtonMask.MOUSE_BUTTON_MASK_LEFT
	)
	if is_left_click or event.is_action_pressed(&"ui_accept"):
		var popup := columns_menu_button.get_popup()
		var idx := popup.get_focused_item()
		if idx != -1 and popup.get_item_submenu_node(idx):
			popup.id_pressed.emit(popup.get_item_id(idx))


func _on_columns_menu_id_pressed(id: int) -> void:
	var popup := columns_menu_button.get_popup()
	var item_idx := popup.get_item_index(id)
	popup.toggle_item_checked(item_idx)
	var checked := popup.is_item_checked(item_idx)
	match id:
		0: # Parent props first
			var cache := registry_table_view.current_cache_data
			cache.parent_props_first = checked
			cache.save()
			registry_table_view.reload_view()
		_:
			var identifier: StringName = popup.get_item_metadata(item_idx)
			registry_table_view.set_column_disabled(identifier, not checked)


func _on_column_submenu_id_pressed(
	action_id: int,
	identifier: StringName,
	submenu: PopupMenu,
) -> void:
	registry_table_view.do_column_menu_action(action_id, identifier)
	registry_table_view.update_column_menu_items(submenu, identifier)


func _on_file_dialog_action(path: String) -> void:
	var res := load(path)
	if res is Registry:
		open_registry(res)
	elif res.get_script():
		YardLogger.error("Tried to open %s as a Registry" % res.get_script().get_global_name())
	else:
		YardLogger.error("Tried to open %s as a Registry" % res.get_class())


func _on_refresh_view_button_pressed() -> void:
	if registry_table_view.current_registry:
		registry_table_view.reload_view()


func _on_reindex_button_pressed() -> void:
	var registry := registry_table_view.current_registry
	if registry:
		RegistryIO.rebuild_property_index(registry)
		YardLogger.info("Registry reindexed for %s." % ", ".join(registry.get_indexed_properties()))


func _on_rescan_button_pressed() -> void:
	var registry := registry_table_view.current_registry
	if not registry:
		return

	var rescan_text := rescan_button.text
	rescan_button.disabled = true
	rescan_button.text = tr("Scanning…")
	# The scan blocks the editor: wait until a frame has drawn the button before starting it.
	await get_tree().process_frame
	await get_tree().process_frame
	var result := RegistryIO.sync_from_scan_directories(registry)
	rescan_button.text = rescan_text
	rescan_button.disabled = false

	registry_table_view.reload_view()
	_update_registries_itemlist()

	var toaster := EditorInterface.get_editor_toaster()
	var registry_name := registry.resource_path.get_file()
	if result.is_empty():
		toaster.push_toast(
			tr("Could not rescan %s: a scan directory does not exist.") % registry_name,
			EditorToaster.SEVERITY_WARNING,
		)
	elif result["added"] or result["removed"]:
		toaster.push_toast(
			tr("Rescanned %s: %d added, %d removed.")
			% [registry_name, result["added"], result["removed"]],
		)
	else:
		toaster.push_toast(
			tr("%s is already up to date (entries: %d).") % [registry_name, registry.size()]
		)


func _on_report_issue_button_pressed() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PluginCFG)
	var repo: String = cfg.get_value("plugin", "repository", "")
	if not repo:
		return

	var tested_versions := "- Reproducible in: %s" % update_manager.get_current_version()
	var url := repo + "/issues/new?template=bug_report.yml"
	url += "&tested-versions=" + tested_versions.uri_encode()
	url += "&godot-version=" + _get_godot_version_text().uri_encode()
	OS.shell_open(url)


## Returns the Godot version in the format the editor's bottom bar copies,
## e.g. "4.5.1.stable.official [f62fdbde1]".
func _get_godot_version_text() -> String:
	var info: Dictionary = Engine.get_version_info()
	var text := "%d.%d" % [info.major, info.minor]
	if info.patch:
		text += ".%d" % info.patch
	text += ".%s.%s" % [info.status, info.build]
	var commit_hash: String = info.hash
	if commit_hash:
		text += " [%s]" % commit_hash.left(9)
	return text


func _on_columns_menu_button_about_to_popup() -> void:
	_populate_columns_popup_menu()


func _on_registry_settings_button_pressed() -> void:
	new_registry_dialog.edited_registry = registry_table_view.current_registry
	new_registry_dialog.popup_with_state(new_registry_dialog.RegistryDialogState.REGISTRY_SETTINGS)


func _on_footer_registry_panel_toggled(toggled_on: bool) -> void:
	registries_container.visible = toggled_on


func _on_registries_split_drag_ended() -> void:
	var unscaled_offset := registries_split.split_offset / EditorInterface.get_editor_scale()
	_editor_state_data.set_registries_split_offset(roundi(unscaled_offset))


func _on_subresources_split_drag_ended() -> void:
	var unscaled_offset := subresources_split.split_offset / EditorInterface.get_editor_scale()
	_editor_state_data.set_subresources_split_offset(roundi(unscaled_offset))


func _on_registry_table_view_registry_changed() -> void:
	_update_registries_itemlist()


func _on_new_registry_dialog_settings_saved() -> void:
	_update_registries_itemlist()
	if (
		new_registry_dialog._state == new_registry_dialog.RegistryDialogState.REGISTRY_SETTINGS
		and new_registry_dialog.edited_registry == registry_table_view.current_registry
	):
		select_registry(_current_registry_uid)


func _on_open_documentation_button_pressed() -> void:
	EditorInterface.get_script_editor().goto_help("class:Registry")


func _on_read_me_button_pressed() -> void:
	read_me_window.popup_centered_ratio(0.5)


func _on_version_button_pressed() -> void:
	update_install_window.popup_centered_ratio(0.5)


func _on_update_manager_update_check_completed(result: UpdateManager.UpdateCheckResult) -> void:
	var color: Color
	match result:
		UpdateManager.UpdateCheckResult.UPDATE_AVAILABLE:
			color = EditorThemeUtils.color_warning
			version_button.tooltip_text = tr("Update available. Click to see details.")
			version_button.icon = EditorThemeUtils.editor_theme.get_icon(&"Warning", &"EditorIcons")
		UpdateManager.UpdateCheckResult.UP_TO_DATE:
			color = EditorThemeUtils.color_message
			version_button.tooltip_text = tr("YARD is up to date.")
			version_button.icon = null
		UpdateManager.UpdateCheckResult.NO_ACCESS:
			color = EditorThemeUtils.color_message
			version_button.tooltip_text = tr("Could not check for updates. Retry later.")
			version_button.icon = null

	var current_version := update_manager.get_current_version()
	version_button.text = current_version
	version_button.add_theme_color_override(&"font_color", color)
	version_button.add_theme_color_override(&"font_hover_color", color.lightened(0.5))
	version_button.add_theme_color_override(&"font_pressed_color", color)
	version_button.add_theme_color_override(&"font_focus_color", color)

	update_install_window.load_info(update_manager.update_info, result, current_version)


func _on_resources_reimported(_resources: Array) -> void:
	if update_install_window.visible:
		update_install_window.grab_focus()
