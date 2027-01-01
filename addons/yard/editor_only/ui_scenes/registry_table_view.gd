# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends PanelContainer

signal registry_changed
## Emitted when [member subresource_tree] or the level shown may have changed.
signal subresource_tree_changed

enum EditMenuAction {
	NONE = -1,
	DELETE_ENTRIES = 0,
	COPY_STRING_ID = 1,
	COPY_UID = 2,
	SHOW_IN_FILESYSTEM = 3,
	DUPLICATE_ENTRIES = 4,
	CUT_CELL_VALUE = 5,
	COPY_CELL_VALUE = 6,
	PASTE_TO_CELL = 7,
	SELECT_ALL = 9,
	INVERT_SELECTION = 10,
	UNSELECT = 11,
	EDIT_CELLS = 12,
	SUBRESOURCES_TABLE = ColumnMenuAction.SUBRESOURCES_TABLE,
}
enum ColumnMenuAction {
	HIDE = 0,
	FROZEN = 1,
	SUBRESOURCES_TABLE = 99,
}

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat
const RegistryIO := Namespace.RegistryIO
const ClassUtils := Namespace.ClassUtils
const ShortcutUtils := Namespace.ShortcutUtils
const EditorThemeUtils := Namespace.EditorThemeUtils
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const PropertyColumnFactory := Namespace.PropertyColumnFactory
const YardLogger := Namespace.YardLogger
const YardSettings := Namespace.YardSettings
const SubresourceFilter := Namespace.SubresourceFilter
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData
const ViewState := Namespace.YardEditorCache.RegistryCacheData.ViewState

const ACTION_SHORTCUTS: Dictionary[EditMenuAction, String] = {
	EditMenuAction.DELETE_ENTRIES: "delete_entries",
	EditMenuAction.DUPLICATE_ENTRIES: "duplicate_entries",
	EditMenuAction.CUT_CELL_VALUE: "cut_cell_clipboard",
	EditMenuAction.COPY_CELL_VALUE: "copy_cell_clipboard",
	EditMenuAction.PASTE_TO_CELL: "paste_cell_clipboard",
	EditMenuAction.SELECT_ALL: "select_all_entries",
}

## Levels of sub-resources listed for a search, even if they are collapsed.
const MAX_SEARCH_DEPTH := 6
const INVALID_UID := "uid://<invalid>"
const STRINGID_COLUMN: StringName = &"string_id"
const UID_COLUMN: StringName = &"uid"

var current_cache_data: RegistryCacheData
var properties_column_info: Array[Dictionary]:
	get:
		return _subresource_stack.back().columns_info if is_in_subresource_view() else _root_properties_column_info
var current_registry: Registry:
	set(new):
		var is_another := new != current_registry
		_store_view_state()
		current_registry = new
		current_cache_data = RegistryCacheData.load_or_default(new) if new else null
		footer.set_current_registry(current_registry)
		if is_another:
			_restore_view_state()
		else:
			reload_view()

## The properties that hold the sub-resources worth listing, as a tree. Each node is a dictionary
## with the [code]path[/code] of the property from the entries, its description as in
## [method Object.get_property_list] ([code]property[/code]), the [code]count[/code] of its
## sub-resources, and its [code]children[/code]. A collapsed node has its children, but not theirs.
var subresource_tree: Array[Dictionary] = []
## If [code]true[/code], the collapsed nodes of [member subresource_tree] have all that is under
## them too, to search in it.
var is_subresource_tree_complete := false:
	set(new):
		if new != is_subresource_tree_complete:
			is_subresource_tree_complete = new
			_update_subresource_tree(_loaded_entries)

## Path of expanded subresource properties. Empty means we're viewing the root registry.
var _subresource_stack: Array[SubresourceFrame] = []
## Rows currently shown by the deepest subresource frame: row_id -> {resource, display_id}.
var _subresource_rows: Dictionary[StringName, Dictionary] = { }
var _root_properties_column_info: Array[Dictionary]
# Kept so that updating subresource_tree doesn't read every entry from its file again. Empty when
# there is nothing to list: the entries may be scenes or textures, which take up a lot of memory.
var _loaded_entries: Dictionary[StringName, Resource] = { }
# What the tree knows of each path, by RegistryCacheData.get_path_key(), until the entries are read
# again: finding it out is slow with thousands of entries.
var _subresource_levels: Dictionary[String, SubresourceLevel] = { }
var _uid_resource_to_inspect: String
var _subresource_to_inspect: Resource
var _context_column: StringName
var _resource_label_priority: int

@onready var data_table: DataTable = %DataTable
@onready var edit_context_menu: PopupMenu = %EditContextMenu
@onready var column_context_menu: PopupMenu = %ColumnContextMenu
@onready var delete_entries_confirmation_dialog := %DeleteEntriesConfirmationDialog
@onready var drag_and_drop_info_panel: PanelContainer = %DragAndDropInfoPanel
@onready var focus_panel: PanelContainer = %FocusPanel
@onready var footer: HBoxContainer = %Footer
@onready var subresource_bar: Container = %SubresourceBar
@onready var subresource_bar_breadcrumb: HBoxContainer = %SubresourceBarBreadcrumb


func _ready() -> void:
	if EditorThemeUtils.is_in_edited_scene(self):
		return

	EditorInterface.get_inspector().property_edited.connect(_on_inspector_property_edited)
	ProjectSettings.settings_changed.connect(_on_project_settings_changed)
	_resource_label_priority = YardSettings.get_setting(YardSettings.RESOURCE_LABEL_PRIORITY)

	data_table.active_cell_changed.connect(_inspect_cell)
	data_table.cell_clicked.connect(_on_cell_clicked)
	data_table.cell_activated.connect(_on_cell_activated)
	data_table.header_clicked.connect(_on_header_clicked)
	data_table.cells_edited.connect(_on_cells_edited)
	data_table.column_resized.connect(_on_column_resized)
	footer.add_entry_requested.connect(_on_footer_add_entry_requested)

	for action: EditMenuAction in ACTION_SHORTCUTS:
		if edit_context_menu.get_item_index(action) != -1:
			var action_string: String = ACTION_SHORTCUTS.get(action, "")
			var shortcut := ShortcutUtils.get_action_shortcut(action_string)
			if shortcut and shortcut.has_valid_event():
				edit_context_menu.set_item_shortcut(
					edit_context_menu.get_item_index(action),
					shortcut,
				)

	var lighter_base_color := EditorThemeUtils.get_base_color(0.6)
	drag_and_drop_info_panel.get_theme_stylebox(&"panel").bg_color = lighter_base_color
	drag_and_drop_info_panel.get_theme_stylebox(&"panel").bg_color.a = 0.8
	focus_panel.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"Focus", &"EditorStyles"))
	_apply_editor_theme_to_table()
	EditorInterface.get_editor_settings().settings_changed.connect(_on_editor_settings_changed)

	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END


func _process(_delta: float) -> void:
	# Too many load() and inspect requests might be the source of the 'Abort trap: 6' crashes
	if (
		(_uid_resource_to_inspect or _subresource_to_inspect)
		and Engine.get_process_frames() % 30 == 0
	):
		if _subresource_to_inspect:
			EditorInterface.edit_resource(_subresource_to_inspect)
			_subresource_to_inspect = null
		elif _uid_resource_to_inspect:
			EditorInterface.edit_resource(load(_uid_resource_to_inspect))
			_uid_resource_to_inspect = ""

	if not get_viewport().gui_is_dragging() and drag_and_drop_info_panel:
		drag_and_drop_info_panel.visible = (
			current_registry and current_registry.is_empty() and not is_in_subresource_view()
		)


func _exit_tree() -> void:
	_store_view_state()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_DRAG_BEGIN:
			_on_drag_begin()
		NOTIFICATION_DRAG_END:
			_on_drag_end()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey:
		# runs prior to shortcut handling
		toggle_edit_menu_items(edit_context_menu)


func _shortcut_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return

	if data_table.has_focus() and edit_context_menu.activate_item_by_event(event):
		get_viewport().set_input_as_handled()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("files"):
		return false

	if not current_registry or is_in_subresource_view():
		return false

	var settings := RegistryIO.get_registry_settings(current_registry)
	var all_class_restrictions := settings.get_all_class_restrictions()
	var scan_rulesets := settings.get_compiled_rulesets()

	for path: String in data.files:
		if ResourceLoader.exists(path):
			if RegistryIO.does_resource_match_class_restrictions(load(path), all_class_restrictions):
				return true

		elif path.ends_with("/"): # is dir
			for scan_ruleset in scan_rulesets:
				if RegistryIO.dir_has_matching_resource(path, scan_ruleset, "", true):
					return true

	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if is_in_subresource_view():
		return

	var n_added := 0

	var settings := RegistryIO.get_registry_settings(current_registry)
	var all_class_restrictions := settings.get_all_class_restrictions()
	var scan_rulesets := settings.get_compiled_rulesets()

	for path: String in data.files:
		if ResourceLoader.exists(path):
			if RegistryIO.does_resource_match_class_restrictions(load(path), all_class_restrictions):
				var status := RegistryIO.add_entry(current_registry, Compat.path_to_uid(path))
				n_added += int(status == OK)

		elif path.ends_with("/"):
			for scan_ruleset in scan_rulesets:
				var matching_paths := RegistryIO.dir_get_matching_resource_paths(
					path,
					scan_ruleset,
					"",
					true,
				)
				for matching_path in matching_paths:
					var status := RegistryIO.add_entry(
						current_registry,
						Compat.path_to_uid(matching_path),
					)
					n_added += int(status == OK)

	YardLogger.info("Added %s new Resources to the registry." % n_added)
	reload_view()
	registry_changed.emit()


## Loads every entry of the registry again, then rebuilds the columns and the rows of the table.
func reload_view() -> void:
	_release_entries()
	_rebuild_view()


func is_in_subresource_view() -> bool:
	return not _subresource_stack.is_empty()


## Returns the properties opened one after the other from the entries to the level shown. Empty for
## the entries themselves.
func get_subresource_path() -> Array[StringName]:
	var path: Array[StringName] = []
	for frame: SubresourceFrame in _subresource_stack:
		path.append(frame.property)
	return path


## Shows the sub-resources at [param path], or the entries if it is empty. The table gets back the
## sort, filter and scroll it had the last time it showed them.
func show_subresource_path(path: Array[StringName]) -> void:
	if path == get_subresource_path():
		return
	current_cache_data.set_view_state(get_subresource_path(), _capture_view_state())
	_set_subresource_path(path)
	data_table.set_active_cell(&"", &"")
	_show_view_state(current_cache_data.get_view_state(path))
	current_cache_data.subresource_path = path
	current_cache_data.save()


func set_subresources_expanded(path: Array[StringName], expanded: bool) -> void:
	current_cache_data.set_path_expanded(path, expanded)
	current_cache_data.save()
	_update_subresource_tree(_loaded_entries)


func do_edit_menu_action(action_id: int) -> void:
	if not current_registry:
		return
	var active_row := data_table.get_active_row()
	var active_column := data_table.get_active_column()
	match action_id:
		EditMenuAction.DELETE_ENTRIES:
			_ask_confirm_delete_entries()
		EditMenuAction.COPY_STRING_ID:
			DisplayServer.clipboard_set(
				str(data_table.get_cell_value(active_row, STRINGID_COLUMN))
			)
		EditMenuAction.COPY_UID:
			DisplayServer.clipboard_set(current_registry.get_uid(active_row))
		EditMenuAction.SHOW_IN_FILESYSTEM:
			var uid := current_registry.get_uid(active_row)
			var path := Compat.uid_to_path(uid)
			EditorInterface.get_file_system_dock().navigate_to_path(path)
		EditMenuAction.DUPLICATE_ENTRIES:
			_duplicate_selected_entries()
		EditMenuAction.SUBRESOURCES_TABLE:
			_enter_subresource_view(active_column)
		EditMenuAction.EDIT_CELLS:
			# Once this menu is closed: closing it would also close the one that edits an enum.
			data_table.edit_cell.call_deferred(active_row, active_column)
		EditMenuAction.CUT_CELL_VALUE:
			data_table.cut()
		EditMenuAction.COPY_CELL_VALUE:
			data_table.copy()
		EditMenuAction.PASTE_TO_CELL:
			data_table.paste()
		EditMenuAction.SELECT_ALL:
			_select_all()
		EditMenuAction.INVERT_SELECTION:
			_invert_selection()
		EditMenuAction.UNSELECT:
			_unselect()


func do_column_menu_action(action_id: int, column: StringName) -> void:
	if not current_registry or not column:
		return

	match action_id:
		ColumnMenuAction.HIDE:
			set_column_disabled(column, true)
		ColumnMenuAction.FROZEN:
			set_column_frozen(column, not is_column_frozen(column))
		ColumnMenuAction.SUBRESOURCES_TABLE:
			_enter_subresource_view(column)


func is_column_frozen(column_id: StringName) -> bool:
	return _resolve_column_storage_key(column_id) in current_cache_data.frozen_columns


func is_column_disabled(column_id: StringName) -> bool:
	return _resolve_column_storage_key(column_id) in current_cache_data.disabled_columns


func set_column_frozen(column_id: StringName, frozen: bool) -> void:
	_set_column_flag(current_cache_data.frozen_columns, column_id, frozen)
	var column := data_table.get_column(column_id)
	if column:
		column.frozen = frozen


func set_column_disabled(column_id: StringName, disabled: bool) -> void:
	_set_column_flag(current_cache_data.disabled_columns, column_id, disabled)
	reload_view()


func set_columns_data(resources: Array[Resource]) -> void:
	_root_properties_column_info = _compute_columns_info(resources)


func get_resource_row_data(
	res: Resource,
	columns_info: Array[Dictionary],
) -> Dictionary[StringName, Variant]:
	if columns_info.is_empty() or not res:
		return { }

	var displayed_props: Dictionary[StringName, bool] = { }
	for prop: Dictionary in res.get_property_list():
		if _can_display_property(prop):
			displayed_props[prop[&"name"]] = true

	var row: Dictionary[StringName, Variant] = { }
	for prop: Dictionary in columns_info:
		var prop_name: StringName = prop[&"name"]
		if is_column_disabled(prop_name) or ClassUtils.is_class_property(prop):
			continue
		if displayed_props.has(prop_name):
			row.set(prop_name, res.get(prop_name))
	return row


func toggle_edit_menu_items(edit_menu: PopupMenu) -> void:
	var row := data_table.get_active_row()
	var col := data_table.get_active_column()
	var has_selected_cell := row != &"" and col != &""
	var has_selected_row := row != &""
	var in_subresource := is_in_subresource_view()
	var row_count := _get_edited_row_count()
	var edited_columns := _get_edited_columns()
	var cell_count := row_count * edited_columns.size()
	var has_editable_property := edited_columns.any(_is_editable_property)
	var is_id_column := col in [UID_COLUMN, STRINGID_COLUMN]
	var is_cell_invalid: bool = not data_table.has_cell(row, col)
	var is_block_invalid := is_cell_invalid and cell_count == 1
	var column := data_table.get_column(col) as PropertyColumn
	var is_read_only := column != null and column.read_only
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.DELETE_ENTRIES),
		!has_selected_row or in_subresource,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.DUPLICATE_ENTRIES),
		!has_selected_row or in_subresource,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.COPY_STRING_ID),
		!has_selected_row,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.COPY_UID),
		!has_selected_row or in_subresource,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.SHOW_IN_FILESYSTEM),
		!has_selected_row or in_subresource,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.EDIT_CELLS),
		(
			!has_selected_cell or is_cell_invalid or is_read_only or not column.has_editor()
			or (is_id_column and (row_count > 1 or in_subresource))
		),
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.CUT_CELL_VALUE),
		!has_selected_cell or is_block_invalid or not has_editable_property,
	)
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.COPY_CELL_VALUE),
		!has_selected_cell or is_block_invalid,
	)
	var can_paste_id := is_id_column and cell_count == 1 and not in_subresource
	edit_menu.set_item_disabled(
		edit_menu.get_item_index(EditMenuAction.PASTE_TO_CELL),
		!has_selected_cell or is_block_invalid or not (has_editable_property or can_paste_id),
	)

	for select_action: int in [
		EditMenuAction.SELECT_ALL,
		EditMenuAction.INVERT_SELECTION,
		EditMenuAction.UNSELECT,
	]:
		edit_menu.set_item_disabled(edit_menu.get_item_index(select_action), false)

	edit_menu.set_item_text(
		edit_menu.get_item_index(EditMenuAction.EDIT_CELLS),
		# A typed value only goes in the active column.
		tr("Edit Cells (%s)") % row_count if row_count > 1 else tr("Edit Cell"),
	)
	edit_menu.set_item_text(
		edit_menu.get_item_index(EditMenuAction.CUT_CELL_VALUE),
		tr("Cut Cell Values (%s)") % cell_count if cell_count > 1 else tr("Cut Cell Value"),
	)
	edit_menu.set_item_text(
		edit_menu.get_item_index(EditMenuAction.COPY_CELL_VALUE),
		tr("Copy Cell Values (%s)") % cell_count if cell_count > 1 else tr("Copy Cell Value"),
	)
	edit_menu.set_item_text(
		edit_menu.get_item_index(EditMenuAction.PASTE_TO_CELL),
		tr("Paste to Cells (%s)") % cell_count if cell_count > 1 else tr("Paste to Cell"),
	)
	var selected_count := data_table.get_selected_rows().size()
	if selected_count > 1:
		edit_menu.set_item_text(
			edit_menu.get_item_index(EditMenuAction.DELETE_ENTRIES),
			tr("Delete Entries (%s)") % selected_count,
		)
		edit_menu.set_item_text(
			edit_menu.get_item_index(EditMenuAction.DUPLICATE_ENTRIES),
			tr("Duplicate Entries (%s)") % selected_count,
		)
	else:
		edit_menu.set_item_text(
			edit_menu.get_item_index(EditMenuAction.DELETE_ENTRIES),
			tr("Delete Entry"),
		)
		edit_menu.set_item_text(
			edit_menu.get_item_index(EditMenuAction.DUPLICATE_ENTRIES),
			tr("Duplicate Entry"),
		)


func update_column_menu_items(menu: PopupMenu, column: StringName) -> void:
	var frozen_idx := menu.get_item_index(ColumnMenuAction.FROZEN)
	if frozen_idx != -1:
		menu.set_item_checked(frozen_idx, is_column_frozen(column))
	_update_subresource_menu_item(menu, column)


## Gives the table the look of the editor, through its theme overrides.
func _apply_editor_theme_to_table() -> void:
	var root := EditorInterface.get_base_control()
	var editor_settings := EditorInterface.get_editor_settings()
	var editor_font_color := root.get_theme_color(&"font_color", &"Editor")
	var accent_color := root.get_theme_color(&"accent_color", &"Editor")
	var main_font := root.get_theme_font(&"main", &"EditorFonts")
	var main_font_size := root.get_theme_font_size(&"main_size", &"EditorFonts")
	var header_color := root.get_theme_color(&"dark_color_2", &"Editor")
	var alternate_row_color := root.get_theme_color(&"dark_color_1", &"Editor")
	if (
		Compat.is_engine_version_equal_or_newer(4, 6)
		and editor_settings.get_setting("interface/theme/style") == "Modern"
	):
		header_color = root.get_theme_color(&"dark_color_1", &"Editor")
		alternate_row_color = root.get_theme_color(&"dark_color_3", &"Editor")
	var header_style := _new_flat_style(header_color)
	var row_selected_style := _new_flat_style(Color(1, 1, 1, 0.20))
	var active_cell_style := StyleBoxFlat.new()
	active_cell_style.draw_center = false
	active_cell_style.anti_aliasing = false
	active_cell_style.set_border_width_all(2)
	active_cell_style.border_color = accent_color
	active_cell_style.expand_margin_right = -1.0
	active_cell_style.expand_margin_bottom = -1.0

	data_table.begin_bulk_theme_override()
	data_table.add_theme_font_override(&"font", main_font)
	data_table.add_theme_font_override(&"header_font", main_font)
	data_table.add_theme_font_size_override(&"font_size", main_font_size)
	data_table.add_theme_font_size_override(&"header_font_size", main_font_size)
	data_table.add_theme_color_override(&"font_color", editor_font_color)
	data_table.add_theme_color_override(
		&"font_readonly_color",
		root.get_theme_color(&"readonly_color", &"EditorProperty"),
	)
	data_table.add_theme_color_override(&"font_selected_color", editor_font_color)
	data_table.add_theme_color_override(&"header_font_color", editor_font_color)
	data_table.add_theme_color_override(&"header_font_filtered_color", accent_color)
	data_table.add_theme_color_override(
		&"grid_color",
		root.get_theme_color(&"dark_color_1", &"Editor").darkened(0.4),
	)
	data_table.add_theme_icon_override(&"sort_arrow", root.get_theme_icon(&"Sort", &"EditorIcons"))
	data_table.add_theme_icon_override(&"filter", root.get_theme_icon(&"Search", &"EditorIcons"))
	data_table.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	data_table.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	data_table.add_theme_stylebox_override(&"header", header_style)
	data_table.add_theme_stylebox_override(&"header_hover", header_style)
	data_table.add_theme_stylebox_override(
		&"row",
		_new_flat_style(root.get_theme_color(&"base_color", &"Editor")),
	)
	data_table.add_theme_stylebox_override(&"row_alternate", _new_flat_style(alternate_row_color))
	data_table.add_theme_stylebox_override(&"row_selected", row_selected_style)
	data_table.add_theme_stylebox_override(&"row_selected_focus", row_selected_style)
	data_table.add_theme_stylebox_override(
		&"selected_cell",
		_new_flat_style(Color(accent_color, 0.25)),
	)
	data_table.add_theme_stylebox_override(&"active_cell", active_cell_style)
	data_table.add_theme_stylebox_override(&"active_cell_unfocused", active_cell_style)
	data_table.add_theme_stylebox_override(
		&"missing_cell",
		_new_flat_style(EditorThemeUtils.get_base_color(0.9)),
	)
	data_table.end_bulk_theme_override()


static func _new_flat_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.anti_aliasing = false
	return style


func _compute_columns_info(resources: Array[Resource]) -> Array[Dictionary]:
	var found_props := _collect_props(resources)
	var grouped := _group_props_by_class(found_props)

	var ordered_groups: Array[String] = ClassUtils.sort_by_inheritance(grouped.keys())
	if not current_cache_data.parent_props_first:
		ordered_groups.reverse()

	var result: Array[Dictionary] = []
	for class_str: String in ordered_groups:
		for prop_name: StringName in grouped[class_str]:
			var prop := found_props[prop_name]
			if _can_display_property(prop) or ClassUtils.is_class_property(prop):
				result.append(prop)
	return result


func _build_columns(
	columns_info: Array[Dictionary],
	include_uid: bool,
) -> Array[DataTableColumn]:
	var columns: Array[DataTableColumn] = []

	if not is_column_disabled(STRINGID_COLUMN):
		var string_id_column := PropertyColumnFactory.create_column(
			{ &"name": STRINGID_COLUMN, &"type": TYPE_STRING },
		)
		string_id_column.title = "String ID"
		string_id_column.custom_font_color = get_theme_color(&"accent_color", &"Editor")
		string_id_column.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		string_id_column.frozen = is_column_frozen(STRINGID_COLUMN)
		columns.append(string_id_column)

	if include_uid and not is_column_disabled(UID_COLUMN):
		var uid_column := PropertyColumnFactory.create_column(
			{ &"name": UID_COLUMN, &"type": TYPE_STRING, &"hint": PROPERTY_HINT_FILE },
		)
		uid_column.title = "UID"
		uid_column.custom_font_color = get_theme_color(&"disabled_font_color", &"Editor")
		uid_column.frozen = is_column_frozen(UID_COLUMN)
		columns.append(uid_column)

	for prop in columns_info:
		var prop_name: String = prop[&"name"]
		if not _can_display_property(prop) or is_column_disabled(prop_name):
			continue

		var column := PropertyColumnFactory.create_column(prop)
		column.frozen = is_column_frozen(column.id)
		columns.append(column)

	return columns


func _collect_props(resources: Array[Resource]) -> Dictionary[StringName, Dictionary]:
	var found_props: Dictionary[StringName, Dictionary] = { }
	for res: Resource in resources:
		if res:
			for prop: Dictionary in res.get_property_list():
				var prop_name: StringName = prop[&"name"]
				if (
					found_props.has(prop_name)
					and (
						_can_display_property(found_props[prop_name])
						or not _can_display_property(prop)
					)
				):
					continue
				found_props[prop_name] = prop
	return found_props


func _group_props_by_class(found_props: Dictionary) -> Dictionary[String, Array]:
	var grouped: Dictionary[String, Array] = { }
	var current_group: Array[String] = []
	var current_class: String

	for prop: Dictionary in found_props.values():
		if ClassUtils.is_class_property(prop):
			if current_group.size() > 0:
				grouped[current_class] = current_group
			current_group = [prop[&"name"]]
			current_class = ClassUtils.get_class_name_or_path_from_prop(prop)
		else:
			current_group.append(prop[&"name"])

	if current_group.size() > 0:
		grouped[current_class] = current_group

	return grouped


func _can_display_property(property_info: Dictionary) -> bool:
	return (
		property_info[&"type"] not in [TYPE_CALLABLE, TYPE_SIGNAL]
		and property_info[&"usage"] & PROPERTY_USAGE_EDITOR != 0
	)


func _enter_subresource_view(property: StringName) -> void:
	if property == &"":
		return
	var path := get_subresource_path()
	path.append(property)
	show_subresource_path(path)


func _set_subresource_path(path: Array[StringName]) -> void:
	_subresource_stack.clear()
	for depth in path.size():
		current_cache_data.set_path_expanded(path.slice(0, depth), true)
		var frame := SubresourceFrame.new()
		frame.property = path[depth]
		_subresource_stack.append(frame)


func _show_view_state(state: ViewState) -> void:
	_set_table_navigation(state)
	data_table.scroll_vertical = state.scroll_row
	data_table.scroll_horizontal = state.scroll_horizontal


func _set_table_navigation(state: ViewState) -> void:
	# Each property sorts and filters the rows again: the previous ones are of no use anymore.
	data_table.clear_rows()
	data_table.filter_column = state.filter_column
	data_table.filter_text = state.filter_text
	data_table.sort_column = state.sort_column
	data_table.sort_ascending = state.sort_ascending
	_rebuild_view()


func _capture_view_state() -> ViewState:
	var state := ViewState.new()
	state.filter_column = data_table.filter_column
	state.filter_text = data_table.filter_text
	state.sort_column = data_table.sort_column
	state.sort_ascending = data_table.sort_ascending
	state.scroll_row = data_table.scroll_vertical
	state.scroll_horizontal = data_table.scroll_horizontal
	return state


func _store_view_state() -> void:
	if not current_cache_data:
		return
	current_cache_data.subresource_path = get_subresource_path()
	current_cache_data.set_view_state(get_subresource_path(), _capture_view_state())
	current_cache_data.save()


func _restore_view_state() -> void:
	_subresource_stack.clear()
	_release_entries()
	if not current_cache_data:
		_set_table_navigation(ViewState.new())
		reload_view()
		return

	var saved_path := current_cache_data.subresource_path
	if not saved_path.is_empty():
		_loaded_entries = current_registry.load_all_blocking()
		_set_subresource_path(_get_existing_path(saved_path, _loaded_entries.values()))
	_show_view_state(current_cache_data.get_view_state(get_subresource_path()))


# The beginning of the path, as far as its properties still hold subresources.
func _get_existing_path(
	path: Array[StringName],
	entries: Array[Resource],
) -> Array[StringName]:
	var existing_path: Array[StringName] = []
	var resources := entries
	for property: StringName in path:
		var columns_info := _compute_columns_info(_skip_known_properties(resources, { }))
		if not _has_subresource_property(columns_info, property):
			break
		existing_path.append(property)
		resources = _get_subresources(resources, property)
	return existing_path


func _release_entries() -> void:
	_loaded_entries = { }
	_subresource_levels = { }


# Unlike reload_view(), doesn't read the entries that are kept loaded from their files again.
func _rebuild_view() -> void:
	if not current_registry:
		footer.toggle_add_entry_fields(false)
		subresource_bar.visible = false
		data_table.columns = []
		data_table.clear_rows()
		_update_subresource_tree({ })
		return

	if is_in_subresource_view():
		_reload_subresource_view()
	else:
		_reload_root_view()


func _reload_root_view() -> void:
	subresource_bar.visible = false
	footer.toggle_add_entry_fields(true)

	var focus_owner := get_viewport().gui_get_focus_owner() if get_viewport() else null
	var table_had_focus := (
		focus_owner and (data_table == focus_owner or data_table.is_ancestor_of(focus_owner))
	)

	var resources: Dictionary[StringName, Resource] = current_registry.load_all_blocking()
	set_columns_data(resources.values())
	_update_subresource_tree(resources)

	var rows: Dictionary[StringName, Dictionary] = { }
	for uid in current_registry.get_all_uids():
		var string_id: StringName = current_registry.get_string_id(uid)
		rows[string_id] = _get_row(string_id)

	var columns := _build_columns(_root_properties_column_info, true)
	for column in columns:
		match column.id:
			UID_COLUMN:
				column.width = current_cache_data.uid_column_width
			STRINGID_COLUMN:
				column.width = current_cache_data.string_id_column_width
			_:
				var width_key := _cache_key(column.id)
				if current_cache_data.property_columns_widths.has(width_key):
					column.width = current_cache_data.property_columns_widths[width_key]
	data_table.columns = columns

	# Keeps the active cell and the selection of the rows that still exist, and sorts the rows.
	data_table.set_rows(rows)

	if table_had_focus:
		data_table.grab_focus()


func _reload_subresource_view() -> void:
	subresource_bar.visible = true
	footer.toggle_add_entry_fields(false)

	var focus_owner := get_viewport().gui_get_focus_owner() if get_viewport() else null
	var table_had_focus := (
		focus_owner and (data_table == focus_owner or data_table.is_ancestor_of(focus_owner))
	)

	var entries: Dictionary[StringName, Resource] = current_registry.load_all_blocking()
	_subresource_rows = _resolve_subresource_leaves()
	_update_subresource_breadcrumb()

	var frame: SubresourceFrame = _subresource_stack.back()
	var leaf_resources: Array[Resource] = []
	for row_id: StringName in _subresource_rows:
		leaf_resources.append(_subresource_rows[row_id][&"resource"])
	frame.columns_info = _compute_columns_info(leaf_resources)
	_update_subresource_tree(entries)

	var rows: Dictionary[StringName, Dictionary] = { }
	for row_id: StringName in _subresource_rows:
		rows[row_id] = _get_row(row_id)

	var columns := _build_columns(frame.columns_info, false)
	for column in columns:
		if column.id == STRINGID_COLUMN:
			column.width = current_cache_data.string_id_column_width
		else:
			var width_key := _cache_key(column.id)
			if current_cache_data.property_columns_widths.has(width_key):
				column.width = current_cache_data.property_columns_widths[width_key]
	data_table.columns = columns

	data_table.set_rows(rows)

	if table_had_focus:
		data_table.grab_focus()


func _get_row(row_id: StringName) -> Dictionary[StringName, Variant]:
	var row: Dictionary[StringName, Variant] = { }
	if is_in_subresource_view():
		var row_data: Dictionary = _subresource_rows[row_id]
		row.set(STRINGID_COLUMN, row_data[&"display_id"])
		row.merge(get_resource_row_data(row_data[&"resource"], properties_column_info))
		return row

	var uid := current_registry.get_uid(row_id)
	row.set(STRINGID_COLUMN, row_id)
	if RegistryIO.is_uid_valid(uid):
		row.set(UID_COLUMN, uid)
		row.merge(get_resource_row_data(current_registry.load_entry(uid), properties_column_info))
	else:
		row.set(UID_COLUMN, INVALID_UID)
	return row


func _get_rows_of(res: Resource) -> Array[StringName]:
	var rows: Array[StringName] = []
	if not current_registry or not res:
		return rows
	if is_in_subresource_view():
		# A subresource may have a row for each place that holds it.
		for row_id: StringName in _subresource_rows:
			if _subresource_rows[row_id].get(&"resource") == res:
				rows.append(row_id)
	else:
		var uid := Compat.path_to_uid(res.resource_path)
		if uid.begins_with("uid://") and current_registry.has_uid(uid):
			rows.append(current_registry.get_string_id(uid))
	return rows


# Each change has the resource and the property that were edited. Unlike reload_view(), doesn't load
# the other entries. The rows stay in place until the table sorts or filters again.
func _update_after_edits(changes: Array[Dictionary]) -> void:
	if not current_registry:
		return
	var resources: Dictionary[Resource, bool] = { }
	var properties: Dictionary[StringName, bool] = { }
	var may_hold_subresources := false
	for change in changes:
		var res: Resource = change.resource
		resources[res] = true
		properties[change.property] = true
		var value: Variant = res.get(change.property)
		if value == null or value is Resource or value is Array:
			may_hold_subresources = true

	for property: StringName in properties:
		_look_again_into(property)
	for property: StringName in get_subresource_path():
		if properties.has(property):
			# The level shown may have more rows, or fewer.
			_rebuild_view()
			return

	var shown_resources: Array[Resource] = []
	for res: Resource in resources:
		var rows := _get_rows_of(res)
		for row_id: StringName in rows:
			data_table.set_row(row_id, _get_row(row_id))
		if not rows.is_empty():
			shown_resources.append(res)
	if not may_hold_subresources:
		return
	if not _loaded_entries.is_empty():
		_update_subresource_tree(_loaded_entries)
	elif not _list_subresources(shown_resources, [], { }).is_empty():
		# The first sub-resource to list.
		_update_subresource_tree(current_registry.load_all_blocking())


func _update_subresource_tree(entries: Dictionary[StringName, Resource]) -> void:
	subresource_tree = _list_subresources(entries.values(), [], { })
	_loaded_entries = entries
	if subresource_tree.is_empty():
		_loaded_entries = { }
	subresource_tree_changed.emit()


# The nodes of subresource_tree for the properties of the resources found at a path. Those left out
# are only looked into again once edited, for edits and deletions to be fast with many entries.
# known_resources are those found at the levels above.
func _list_subresources(
	resources: Array[Resource],
	path: Array[StringName],
	known_resources: Dictionary[Resource, bool],
) -> Array[Dictionary]:
	var nodes: Array[Dictionary] = []
	if is_subresource_tree_complete:
		known_resources = known_resources.duplicate()
		for res: Resource in resources:
			known_resources[res] = true
	var level := _get_subresource_level(path, resources)
	for property_name: StringName in level.properties:
		var property_path: Array[StringName] = path.duplicate()
		property_path.append(property_name)
		# The level shown is always in the tree, for its node to be selected.
		var is_shown := get_subresource_path().slice(0, property_path.size()) == property_path
		if level.left_out.get(property_name, false) and not is_shown:
			continue
		var property := level.properties[property_name]
		var subresources := _get_subresources(resources, property_name)
		var is_listed := (
			not subresources.is_empty() and SubresourceFilter.is_listed(property, subresources)
		)
		level.left_out[property_name] = not is_listed
		if not is_listed and not is_shown:
			continue
		var children: Array[Dictionary] = []
		if (
			current_cache_data.is_path_expanded(path)
			or _is_worth_searching(subresources, property_path, known_resources)
		):
			children = _list_subresources(subresources, property_path, known_resources)
		nodes.append(
			{
				&"path": property_path,
				&"property": property,
				&"count": subresources.size(),
				&"children": children,
			}
		)
	return nodes


# Resources may hold each other: a path that leads to nothing new could go on forever.
func _is_worth_searching(
	subresources: Array[Resource],
	path: Array[StringName],
	known_resources: Dictionary[Resource, bool],
) -> bool:
	return (
		is_subresource_tree_complete
		and path.size() < MAX_SEARCH_DEPTH
		and subresources.any(func(res: Resource) -> bool: return not known_resources.has(res))
	)


func _get_subresource_level(
	path: Array[StringName],
	resources: Array[Resource],
) -> SubresourceLevel:
	var path_key := RegistryCacheData.get_path_key(path)
	if not _subresource_levels.has(path_key):
		_subresource_levels[path_key] = SubresourceLevel.new()
	var level := _subresource_levels[path_key]
	var new_resources := _skip_known_properties(resources, level.known_sources)
	if new_resources.is_empty():
		return level
	var columns_info := properties_column_info # Already up to date for the level shown.
	if path != get_subresource_path():
		columns_info = _compute_columns_info(new_resources)
	for property: Dictionary in columns_info:
		var property_name: StringName = property[&"name"]
		if _can_hold_subresources(property) and not level.properties.has(property_name):
			level.properties[property_name] = property
	return level


# After an edit, the tree may have to list the property it left out, or something that it now holds.
func _look_again_into(property: StringName) -> void:
	for path_key: String in _subresource_levels:
		var level := _subresource_levels[path_key]
		level.left_out.erase(property)
		if property in path_key.split(":"):
			level.left_out.clear()


static func _get_subresources(
	resources: Array[Resource],
	property: StringName,
) -> Array[Resource]:
	var subresources: Array[Resource] = []
	for res: Resource in resources:
		var value: Variant = res.get(property) if res else null
		if value is Resource:
			subresources.append(value)
		elif value is Array:
			for element: Variant in value:
				if element is Resource:
					subresources.append(element)
	return subresources


# Listing the properties of a resource is slow, so only one resource of each script is kept. Tool
# scripts and native classes may give each resource its own properties, as ShaderMaterial does.
static func _skip_known_properties(
	resources: Array[Resource],
	known_sources: Dictionary[Variant, bool],
) -> Array[Resource]:
	return resources.filter(
		func(res: Resource) -> bool:
			if not res:
				return false
			var source: Variant = res.get_instance_id()
			var script: Script = res.get_script()
			if script and not script.is_tool() and script.get_instance_base_type() == &"Resource":
				source = script
			var is_known := known_sources.has(source)
			known_sources[source] = true
			return not is_known,
	)


## Walks the whole subresource stack from the root registry entries down to the deepest
## level, expanding Array[Resource] properties into one row per element along the way.
## Returns row_id -> {resource, display_id, file_resource}. A Resource property keeps its
## parent's row_id; an Array element appends ":n" to it. row_id is an opaque key, never parsed.
## file_resource is the file-backed resource that saves this row's resource, held to keep it loaded.
func _resolve_subresource_leaves() -> Dictionary[StringName, Dictionary]:
	var current: Array[Dictionary] = []
	for uid in current_registry.get_all_uids():
		if not RegistryIO.is_uid_valid(uid):
			continue
		var string_id := current_registry.get_string_id(uid)
		var entry := current_registry.load_entry(uid)
		current.append(
			{
				&"row_id": string_id,
				&"resource": entry,
				&"display_id": String(string_id),
				&"file_resource": entry,
			}
		)

	for frame: SubresourceFrame in _subresource_stack:
		var next: Array[Dictionary] = []
		for item: Dictionary in current:
			var parent_res: Resource = item[&"resource"]
			if not parent_res or frame.property not in parent_res:
				continue
			var parent_file_res: Resource = item[&"file_resource"]
			var value: Variant = parent_res.get(frame.property)
			if value is Array:
				var arr: Array = value
				for i in arr.size():
					if arr[i] is not Resource:
						continue
					var element: Resource = arr[i]
					next.append(
						{
							&"row_id": StringName("%s:%d" % [item[&"row_id"], i]),
							&"resource": element,
							&"display_id": "%s[%d]" % [item[&"display_id"], i],
							&"file_resource": parent_file_res if element.is_built_in() else element,
						}
					)
			elif value is Resource:
				var sub_res: Resource = value
				next.append(
					{
						&"row_id": item[&"row_id"],
						&"resource": sub_res,
						&"display_id": item[&"display_id"],
						&"file_resource": parent_file_res if sub_res.is_built_in() else sub_res,
					}
				)
		current = next

	var result: Dictionary[StringName, Dictionary] = { }
	for item: Dictionary in current:
		result[item[&"row_id"]] = item
	return result


## True if this property is a Resource, or an Array[Resource]-like typed array,
## and so can be expanded into a subresource table.
static func _can_hold_subresources(property: Dictionary) -> bool:
	var type: Variant.Type = property[&"type"]
	var hint: PropertyHint = property[&"hint"]
	var hint_string: String = property[&"hint_string"]
	if type == TYPE_OBJECT and hint == PROPERTY_HINT_RESOURCE_TYPE:
		return not hint_string.is_empty()
	if type == TYPE_ARRAY and hint == PROPERTY_HINT_TYPE_STRING:
		var element_class := hint_string.get_slice(":", 1) if ":" in hint_string else ""
		return not element_class.is_empty() and ClassUtils.is_class_of(element_class, "Resource")
	return false


static func _has_subresource_property(
	columns_info: Array[Dictionary],
	property_name: StringName,
) -> bool:
	return columns_info.any(
		func(property: Dictionary) -> bool:
			return property[&"name"] == property_name and _can_hold_subresources(property),
	)


## Cache keys for property columns are namespaced by the current subresource path
## ("weapon:attachments:damage") so a subresource property never collides with a root
## property of the same name. UID and String ID stay unprefixed and shared across views.
func _cache_key(column_id: StringName) -> StringName:
	var parts: PackedStringArray = []
	for frame: SubresourceFrame in _subresource_stack:
		parts.append(frame.property)
	var path := ":".join(parts)
	return StringName("%s:%s" % [path, column_id]) if path else column_id


## Storage key used in disabled_columns/frozen_columns. UID and String ID stay shared
## and unprefixed across views; other columns are namespaced via _cache_key().
func _resolve_column_storage_key(column_id: StringName) -> StringName:
	if column_id in [UID_COLUMN, STRINGID_COLUMN]:
		return column_id
	return _cache_key(column_id)


## Adds or removes the column's storage key from a cache list (frozen_columns, disabled_columns),
## then saves the cache.
func _set_column_flag(
	flagged_columns: Array[StringName],
	column_id: StringName,
	enabled: bool,
) -> void:
	var key := _resolve_column_storage_key(column_id)
	if not enabled:
		flagged_columns.erase(key)
	elif key not in flagged_columns:
		flagged_columns.append(key)
	current_cache_data.save()


## Rebuilds the breadcrumb as one clickable crumb per level (root registry included),
## the current (deepest) level shown as plain text with its row count.
func _update_subresource_breadcrumb() -> void:
	for child: Node in subresource_bar_breadcrumb.get_children():
		child.queue_free()

	var root_label := current_registry.resource_path.get_file() if current_registry else ""
	_add_breadcrumb_crumb(root_label, 0, _subresource_stack.is_empty())

	for i in _subresource_stack.size():
		var frame: SubresourceFrame = _subresource_stack[i]
		var is_current := i == _subresource_stack.size() - 1
		var label := String(frame.property).capitalize()
		if is_current:
			label += " (%d)" % _subresource_rows.size()
		_add_breadcrumb_crumb(label, i + 1, is_current)


func _add_breadcrumb_crumb(label: String, depth: int, is_current: bool) -> void:
	if depth > 0:
		var separator := Label.new()
		separator.text = "›"
		separator.modulate.a = 0.5
		subresource_bar_breadcrumb.add_child(separator)

	if is_current:
		var current_label := Label.new()
		var accent_color := get_theme_color(&"accent_color", &"Editor")
		current_label.text = label
		current_label.add_theme_color_override(&"font_color", accent_color)
		subresource_bar_breadcrumb.add_child(current_label)
	else:
		var crumb := Button.new()
		crumb.text = label
		crumb.theme_type_variation = &"FlatButton"
		crumb.pressed.connect(_on_breadcrumb_crumb_pressed.bind(depth))
		subresource_bar_breadcrumb.add_child(crumb)


# The resource shown in a row, and the file_resource that saves it, as in _subresource_rows.
func _get_row_source(row_id: StringName) -> Dictionary:
	if is_in_subresource_view():
		return _subresource_rows[row_id]
	var uid := current_registry.get_uid(row_id)
	var entry: Resource = load(uid) if RegistryIO.is_uid_valid(uid) else null
	return { &"resource": entry, &"file_resource": entry }


## Sets the properties edited in the table (see [signal DataTable.cells_edited]), as one undo-able
## action that also updates the rows. Returns the edits that their resource refuses.
func _apply_property_edits(edits: Array[Dictionary]) -> Array[Dictionary]:
	var refused: Array[Dictionary] = []
	# Several rows may show the same resource: the last one wins.
	var changes: Dictionary[Array, Dictionary] = { }
	var action_name := ""
	for edit in edits:
		var property: StringName = edit.column
		var source := _get_row_source(edit.row)
		var res: Resource = source.resource
		# The column only knows one type, but each resource may declare its own.
		var types := ClassUtils.get_property_declared_types(res, property)
		var new_value: Variant = edit.get(&"new_value")
		if res and not edit.has(&"new_value"):
			new_value = ClassUtils.get_default_value(res, property)
		new_value = ClassUtils.convert_implicitly(new_value, types)
		var old_value: Variant = res.get(property) if res else null
		var is_refused := not ClassUtils.is_assignable(new_value, types)
		if is_refused:
			refused.append(edit)
		if is_refused or (typeof(old_value) == typeof(new_value) and old_value == new_value):
			# The table already shows the new value: put the previous one back.
			data_table.set_cell_value(edit.row, property, edit.old_value)
			continue
		action_name = "Set %s" % _get_cell_name(edit)
		changes[[res, property]] = {
			&"resource": res,
			&"file_resource": source.file_resource,
			&"property": property,
			&"old_value": old_value,
			&"new_value": ClassUtils.duplicate_value(
				ClassUtils.convert_collection(new_value, old_value),
			),
		}
	if changes.is_empty():
		return refused

	if changes.size() > 1:
		action_name = "Set %d cells" % changes.size()
	var file_resources: Dictionary[Resource, bool] = { }
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(action_name, UndoRedo.MERGE_DISABLE, current_registry)
	for change: Dictionary in changes.values():
		# A sub-resource that was never saved would use the history of the open scene, and an action
		# only has one.
		undo_redo.force_fixed_history()
		undo_redo.add_do_property(change.resource, change.property, change.new_value)
		undo_redo.force_fixed_history()
		undo_redo.add_undo_property(change.resource, change.property, change.old_value)
		if change.file_resource != change.resource:
			file_resources[change.file_resource] = true
	for file_resource: Resource in file_resources:
		# A built-in resource is only saved with its file, and the editor only saves edited files.
		# Calling file_resource in the action marks it as edited, and keeps it loaded.
		undo_redo.add_do_method(file_resource, &"emit_changed")
		undo_redo.add_undo_method(file_resource, &"emit_changed")
	# The table shows a copy of the values (DataTable._rows): update it on redo as well as undo.
	undo_redo.add_do_method(self, &"_update_after_edits", changes.values())
	undo_redo.add_undo_method(self, &"_update_after_edits", changes.values())
	undo_redo.commit_action()
	return refused


# The selected cells are edited together, unless the active one isn't among them.
func _is_active_cell_selected() -> bool:
	return (
		data_table.is_row_selected(data_table.get_active_row())
		and data_table.get_selected_columns().has(data_table.get_active_column())
	)


func _get_edited_row_count() -> int:
	return data_table.get_selected_rows().size() if _is_active_cell_selected() else 1


func _get_edited_columns() -> Array[StringName]:
	if _is_active_cell_selected():
		return data_table.get_selected_columns()
	return [data_table.get_active_column()]


func _is_editable_property(column_id: StringName) -> bool:
	var column := data_table.get_column(column_id)
	return column and not column.read_only and column_id not in [UID_COLUMN, STRINGID_COLUMN]


func _edit_id(row_id: StringName, column: StringName, new_value: String) -> void:
	if is_in_subresource_view():
		YardLogger.warn(
			"String ID is read-only in sub-resource view. Go back to the main view to rename entries."
		)
	elif column == STRINGID_COLUMN and new_value:
		RegistryIO.rename_entry(current_registry, row_id, new_value)
	elif column == UID_COLUMN and new_value:
		var uid := current_registry.get_uid(row_id)
		RegistryIO.change_entry_uid(current_registry, uid, new_value)
	reload_view()


func _report_refused(refused: Array[Dictionary], set_count: int) -> void:
	var details := PackedStringArray()
	var past_end_count := 0
	for edit in refused:
		if edit.row == &"" or edit.column == &"":
			past_end_count += 1
		elif edit.has(&"new_value"):
			details.append("%s (%s)" % [_get_cell_name(edit), str(edit.new_value).left(40)])
		else:
			details.append(_get_cell_name(edit))
	if past_end_count > 0:
		details.append("%d past the end of the table" % past_end_count)
	YardLogger.warn("Cells that can't have the new value: %s" % ", ".join(details))
	EditorInterface.get_editor_toaster().push_toast(
		tr("Cells set: %d, refused: %d") % [set_count, refused.size()],
		EditorToaster.SEVERITY_WARNING,
	)


func _get_cell_name(edit: Dictionary) -> String:
	return "%s—>%s" % [data_table.get_cell_value(edit.row, STRINGID_COLUMN), edit.column]


func _ask_confirm_delete_entries() -> void:
	var selected_count := data_table.get_selected_rows().size()
	if selected_count > 1:
		delete_entries_confirmation_dialog.dialog_text = (
			tr("Are you sure you want to delete the selected entries (%d)?") % selected_count
		)
	else:
		delete_entries_confirmation_dialog.dialog_text = (
			tr("Are you sure you want to delete this entry?")
		)
	delete_entries_confirmation_dialog.show()


func _add_entry_from_picker(res: Resource, string_id: String, target_dir: String) -> void:
	var res_is_file := res.resource_path and ResourceLoader.exists(res.resource_path)
	string_id = string_id.strip_edges()
	if not res_is_file:
		var chosen_dir := (
			target_dir
			if target_dir
			else current_registry.resource_path.get_base_dir()
		)
		var save_path := chosen_dir.path_join(string_id + ".tres")
		if ResourceLoader.exists(save_path):
			YardLogger.error(
				"A file already exists at '%s'. Choose a different String ID or save the resource manually first."
				% save_path
			)
			return
		var save_status := ResourceSaver.save(res, save_path, ResourceSaver.FLAG_CHANGE_PATH)
		if save_status != OK:
			YardLogger.error("Failed to save resource to '%s'." % save_path)
			return
		EditorInterface.get_editor_toaster().push_toast(tr("Resource saved to %s") % save_path)
		res = load(save_path) # Required because of race condition shinenigans I guess

	var uid := Compat.path_to_uid(res.resource_path)

	var adding_status := RegistryIO.add_entry(current_registry, uid, string_id)
	match adding_status:
		OK:
			if res_is_file:
				footer.clear_resource_picker()
			footer.clear_string_id_line_edit()
			reload_view()
			registry_changed.emit()
		ERR_ALREADY_EXISTS:
			YardLogger.error("An entry with the same UID already exists in the registry.")
		ERR_CANT_ACQUIRE_RESOURCE:
			YardLogger.error(
				"This resource is not saved as a file. Click [b]v[/b] then [b]Save[/b] on the resource picker to save it first."
			)
		ERR_INVALID_PARAMETER:
			YardLogger.error(
				"The String ID is invalid. It must not start with 'uid://' or contain commas."
			)
		ERR_DATABASE_CANT_WRITE:
			YardLogger.error("This resource doesn't match the registry class restriction.")
		_:
			YardLogger.error("Failed to add entry to the registry.")


func _update_subresource_menu_item(menu: PopupMenu, col: StringName) -> void:
	var can_open := _has_subresource_property(properties_column_info, col)
	var item_idx := menu.get_item_index(ColumnMenuAction.SUBRESOURCES_TABLE)
	var already_present := item_idx != -1

	if can_open == already_present:
		return

	if can_open:
		menu.add_separator()
		menu.add_item(tr("Show Sub-resources"), ColumnMenuAction.SUBRESOURCES_TABLE)
		menu.set_item_icon(menu.item_count - 1, get_theme_icon(&"Object", &"EditorIcons"))
	else:
		menu.remove_item(item_idx)
		menu.remove_item(item_idx - 1) # the separator added alongside it


func _delete_selected_entries() -> void:
	for string_id: StringName in data_table.get_selected_rows():
		var uid := current_registry.get_uid(string_id)
		if RegistryIO.erase_entry(current_registry, uid) == OK:
			data_table.remove_row(string_id)
			_loaded_entries.erase(string_id)
		else:
			YardLogger.error(
				"Failed to remove %s from %s." % [uid, current_registry.resource_path.get_file()],
			)

	data_table.set_active_cell(&"", &"")
	_update_subresource_tree(_loaded_entries)
	registry_changed.emit()


func _duplicate_selected_entries() -> void:
	for string_id: StringName in data_table.get_selected_rows():
		var uid := current_registry.get_uid(string_id)
		if RegistryIO.duplicate_entry(current_registry, uid) != OK:
			YardLogger.error(
				"Failed to duplicate %s in %s." % [uid, current_registry.resource_path.get_file()],
			)
	reload_view()
	registry_changed.emit()


func _select_all() -> void:
	data_table.select_all()


func _invert_selection() -> void:
	var inverted: Array[StringName] = []
	for row: StringName in data_table.get_displayed_rows():
		if not data_table.is_row_selected(row):
			inverted.append(row)
	data_table.set_selected_rows(inverted)


func _unselect() -> void:
	data_table.deselect_all()


func _on_drag_begin() -> void:
	if not current_registry or is_in_subresource_view():
		drag_and_drop_info_panel.visible = false
		return
	var drag_data: Variant = get_viewport().gui_get_drag_data()
	var can_drop := drag_data != null and _can_drop_data(Vector2.ZERO, drag_data)
	drag_and_drop_info_panel.visible = can_drop or current_registry.is_empty()
	focus_panel.visible = can_drop


func _on_drag_end() -> void:
	drag_and_drop_info_panel.hide()
	focus_panel.hide()


## Inspects the resource of a cell, or else the entry of its row.
func _inspect_cell(row_id: StringName, col: StringName) -> void:
	if row_id == &"" or col == &"":
		return

	var cell_value: Variant = data_table.get_cell_value(row_id, col)
	if cell_value is Resource:
		_subresource_to_inspect = cell_value
		_uid_resource_to_inspect = ""
		return

	_subresource_to_inspect = null
	if is_in_subresource_view():
		var row_data: Dictionary = _subresource_rows.get(row_id, { })
		var res: Resource = row_data.get(&"resource")
		if res and not res.resource_path.is_empty():
			_uid_resource_to_inspect = Compat.path_to_uid(res.resource_path)
		elif res:
			_subresource_to_inspect = res
	else:
		var uid: StringName = current_registry.get_uid(row_id)
		if RegistryIO.is_uid_valid(uid):
			_uid_resource_to_inspect = uid


func _on_cell_clicked(
	_row_id: StringName,
	_col: StringName,
	_at_position: Vector2,
	mouse_button_index: int,
) -> void:
	match mouse_button_index:
		MOUSE_BUTTON_LEFT:
			# Inspects the entry again, even when the click doesn't move the active cell. Removing a
			# row from the selection leaves it in another row.
			_inspect_cell(data_table.get_active_row(), data_table.get_active_column())
		MOUSE_BUTTON_RIGHT:
			edit_context_menu.popup(Rect2(DisplayServer.mouse_get_position(), Vector2.ZERO))


func _on_cell_activated(row_id: StringName, col: StringName) -> void:
	var column := data_table.get_column(col)
	if not column or not data_table.has_cell(row_id, col):
		return
	if column.read_only:
		YardLogger.warn("%s is read-only." % column.id)
	elif column is PropertyColumn and not (column as PropertyColumn).has_editor():
		YardLogger.warn("There is no editor for this type of cell.")


func _on_header_clicked(column: StringName, _at_position: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index == MOUSE_BUTTON_RIGHT:
		_context_column = column
		column_context_menu.popup(Rect2(DisplayServer.mouse_get_position(), Vector2.ZERO))


func _on_cells_edited(edits: Array[Dictionary], refused: Array[Dictionary]) -> void:
	var is_one_cell := (
		_get_edited_row_count() == 1 and _get_edited_columns().size() == 1
		and edits.size() + refused.size() == 1
	)
	var all_refused := refused.duplicate()
	var property_edits: Array[Dictionary] = []
	for edit in edits:
		if edit.column not in [UID_COLUMN, STRINGID_COLUMN]:
			property_edits.append(edit)
		elif is_one_cell and edit.has(&"new_value"):
			_edit_id(edit.row, edit.column, edit.new_value)
		else:
			# Changing an ID saves the registry at once, and can't be undone.
			data_table.set_cell_value(edit.row, edit.column, edit.old_value)
			all_refused.append(edit)
	all_refused.append_array(_apply_property_edits(property_edits))
	if not all_refused.is_empty():
		_report_refused(all_refused, edits.size() + refused.size() - all_refused.size())


func _on_column_resized(column: StringName, new_width: float) -> void:
	match column:
		UID_COLUMN:
			current_cache_data.uid_column_width = new_width
		STRINGID_COLUMN:
			current_cache_data.string_id_column_width = new_width
		_:
			current_cache_data.property_columns_widths[_cache_key(column)] = new_width

	current_cache_data.save()


func _on_inspector_property_edited(property: StringName) -> void:
	var res := EditorInterface.get_inspector().get_edited_object() as Resource
	if not res:
		return
	if property == &"script" and not _get_rows_of(res).is_empty():
		# The properties of the resource, and so the columns, may have changed.
		reload_view()
	else:
		_update_after_edits([{ &"resource": res, &"property": property }])


func _on_project_settings_changed() -> void:
	var priority: int = YardSettings.get_setting(YardSettings.RESOURCE_LABEL_PRIORITY)
	if priority == _resource_label_priority:
		return
	_resource_label_priority = priority
	reload_view()


func _on_editor_settings_changed() -> void:
	if not is_inside_tree():
		return
	for setting in EditorInterface.get_editor_settings().get_changed_settings():
		if (
			setting in ["interface/editor/main_font_size", "interface/editor/display_scale"]
			or setting.begins_with("interface/theme")
		):
			# Waits for the editor to rebuild its theme.
			get_tree().create_timer(3.0).timeout.connect(_apply_editor_theme_to_table)
			return


func _on_edit_context_menu_id_pressed(id: int) -> void:
	do_edit_menu_action(id)


func _on_column_context_menu_id_pressed(id: int) -> void:
	do_column_menu_action(id, _context_column)


func _on_delete_entries_confirmation_dialog_confirmed() -> void:
	_delete_selected_entries()


func _on_edit_context_menu_about_to_popup() -> void:
	toggle_edit_menu_items(edit_context_menu)
	_update_subresource_menu_item(edit_context_menu, data_table.get_active_column())


func _on_column_context_menu_about_to_popup() -> void:
	update_column_menu_items(column_context_menu, _context_column)


func _on_breadcrumb_crumb_pressed(depth: int) -> void:
	show_subresource_path(get_subresource_path().slice(0, depth))


func _on_footer_add_entry_requested(res: Resource, string_id: String, target_dir: String) -> void:
	_add_entry_from_picker(res, string_id, target_dir)


## What the sub-resource tree knows of the resources found at a path.
class SubresourceLevel:
	## Those that can hold sub-resources, by name.
	var properties: Dictionary[StringName, Dictionary] = { }
	## Whether the tree leaves out a property. Absent if it has yet to look into it.
	var left_out: Dictionary[StringName, bool] = { }
	## Where [member properties] come from: scripts, or IDs of resources.
	var known_sources: Dictionary[Variant, bool] = { }


## One level of subresource table navigation: the property that was expanded,
## and the column set resolved for the resources currently shown at that level.
class SubresourceFrame:
	var property: StringName
	var columns_info: Array[Dictionary] = []
