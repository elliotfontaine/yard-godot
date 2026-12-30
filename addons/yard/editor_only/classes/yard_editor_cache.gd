# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends Object

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat
const RegistryIO := Namespace.RegistryIO

const _BASE_DIR := "res://.godot/plugins/yard/"


class RegistryCacheData:
	const _REGISTRY_CACHE_VERSION := 5
	const _REGISTRIES_DIR := _BASE_DIR + "registries/"
	const _SECTION_GENERAL := "general"
	const _SECTION_TABLE := "table"
	const _SECTION_ROOT_VIEW := "root_view"
	const _SECTION_SUBRESOURCE_VIEW := "subresource_view"
	const _SUBRESOURCE_VIEW_PREFIX := "subresource_view:"
	const BUILTIN_RESOURCE_PROPERTIES: Array[StringName] = [
		&"script",
		&"resource_local_to_scene",
		&"resource_path",
		&"resource_name",
		&"metadata/_custom_type_script",
	]
	var version: int = _REGISTRY_CACHE_VERSION
	var disabled_columns: Array[StringName] = BUILTIN_RESOURCE_PROPERTIES.duplicate() # = hidden columns
	var frozen_columns: Array[StringName] = [&"string_id", &"uid"]
	var parent_props_first: bool = false
	var uid_column_width: float = 200.0
	var string_id_column_width: float = 200.0
	var property_columns_widths: Dictionary[StringName, float] = { }
	var root_view := RegistryCacheData.ViewState.new()
	## Properties opened from the root to the subresource level shown. Empty = root view.
	var subresource_path: Array[StringName] = []
	## Paths unfolded in the subresource tree, as given by [method get_path_key].
	var expanded_paths: Array[String] = []
	## State of each subresource level shown so far, by [method get_path_key].
	var subresource_views: Dictionary[String, RegistryCacheData.ViewState] = { }

	var _registry: Registry


	func _init(registry: Registry) -> void:
		_registry = registry


	func save() -> Error:
		var cfg := ConfigFile.new()
		cfg.set_value(_SECTION_GENERAL, "version", version)
		cfg.set_value(_SECTION_TABLE, "disabled_columns", disabled_columns)
		cfg.set_value(_SECTION_TABLE, "frozen_columns", frozen_columns)
		cfg.set_value(_SECTION_TABLE, "parent_props_first", parent_props_first)
		cfg.set_value(_SECTION_TABLE, "uid_column_width", uid_column_width)
		cfg.set_value(_SECTION_TABLE, "string_id_column_width", string_id_column_width)
		cfg.set_value(_SECTION_TABLE, "property_columns_widths", property_columns_widths)
		root_view.write(cfg, _SECTION_ROOT_VIEW)
		cfg.set_value(_SECTION_SUBRESOURCE_VIEW, "path", subresource_path)
		cfg.set_value(_SECTION_SUBRESOURCE_VIEW, "expanded_paths", expanded_paths)
		for path_key: String in subresource_views:
			subresource_views[path_key].write(cfg, _SUBRESOURCE_VIEW_PREFIX + path_key)
		DirAccess.make_dir_recursive_absolute(_REGISTRIES_DIR)
		return cfg.save(_get_registry_cache_path(_registry))


	static func load_or_default(registry: Registry) -> RegistryCacheData:
		var data := RegistryCacheData.new(registry)
		var cfg := ConfigFile.new()
		if cfg.load(_get_registry_cache_path(registry)) != OK:
			data.save()
			return data

		data.version = cfg.get_value(_SECTION_GENERAL, "version", data.version)
		if data.version != _REGISTRY_CACHE_VERSION:
			RegistryCacheData._update_format(data, cfg)

		data.disabled_columns = cfg.get_value(
			_SECTION_TABLE,
			"disabled_columns",
			data.disabled_columns,
		)
		data.frozen_columns = cfg.get_value(_SECTION_TABLE, "frozen_columns", data.frozen_columns)
		data.parent_props_first = cfg.get_value(
			_SECTION_TABLE,
			"parent_props_first",
			data.parent_props_first,
		)
		data.uid_column_width = cfg.get_value(
			_SECTION_TABLE,
			"uid_column_width",
			data.uid_column_width,
		)
		data.string_id_column_width = cfg.get_value(
			_SECTION_TABLE,
			"string_id_column_width",
			data.string_id_column_width,
		)
		data.property_columns_widths = cfg.get_value(
			_SECTION_TABLE,
			"property_columns_widths",
			data.property_columns_widths,
		)
		data.root_view = RegistryCacheData.ViewState.read(cfg, _SECTION_ROOT_VIEW)
		data.subresource_path = cfg.get_value(
			_SECTION_SUBRESOURCE_VIEW,
			"path",
			data.subresource_path,
		)
		data.expanded_paths = cfg.get_value(
			_SECTION_SUBRESOURCE_VIEW,
			"expanded_paths",
			data.expanded_paths,
		)
		for section: String in cfg.get_sections():
			if section.begins_with(_SUBRESOURCE_VIEW_PREFIX):
				var path_key := section.trim_prefix(_SUBRESOURCE_VIEW_PREFIX)
				data.subresource_views[path_key] = RegistryCacheData.ViewState.read(cfg, section)
		return data


	func get_view_state(path: Array[StringName]) -> ViewState:
		if path.is_empty():
			return root_view
		return subresource_views.get(get_path_key(path), RegistryCacheData.ViewState.new())


	func set_view_state(path: Array[StringName], state: ViewState) -> void:
		if path.is_empty():
			root_view = state
		else:
			subresource_views[get_path_key(path)] = state


	func is_path_expanded(path: Array[StringName]) -> bool:
		# The root of the tree is hidden: nothing could unfold it.
		return path.is_empty() or get_path_key(path) in expanded_paths


	func set_path_expanded(path: Array[StringName], expanded: bool) -> void:
		var path_key := get_path_key(path)
		if not expanded:
			expanded_paths.erase(path_key)
		elif path_key not in expanded_paths:
			expanded_paths.append(path_key)


	## Returns a path as a single string, like [code]"weapon:attachments"[/code].
	static func get_path_key(path: Array[StringName]) -> String:
		return ":".join(path)


	static func erase(registry: Registry) -> void:
		var path := _get_registry_cache_path(registry)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


	static func _get_registry_cache_path(registry: Registry) -> String:
		var uid := Compat.path_to_uid(registry.resource_path)
		var uid_str := uid.trim_prefix("uid://")
		return _REGISTRIES_DIR + uid_str + ".cfg"


	static func _update_format(_data: RegistryCacheData, _old_cfg: ConfigFile) -> void:
		# Migrate old cache formats here when _REGISTRY_CACHE_VERSION is incremented.
		if _data.version < 2:
			_data.parent_props_first = false
			_data.version = 2

		if _data.version < 3:
			_data.frozen_columns = [&"string_id", &"uid"]
			_data.version = 3

		if _data.version < 4:
			_data.version = 4

		if _data.version < 5:
			# expanded_paths and subresource_views are new: their defaults apply.
			_data.version = 5

		_data.version = _REGISTRY_CACHE_VERSION


	class ViewState:
		var filter_column: StringName = &""
		var filter_text: String = ""
		var sort_column: StringName = &"string_id"
		var sort_ascending: bool = true
		var scroll_row: float = 0.0 # Vertical scroll, in rows (fractional)
		var scroll_horizontal: int = 0 # In pixels


		func write(cfg: ConfigFile, section: String) -> void:
			cfg.set_value(section, "filter_column", filter_column)
			cfg.set_value(section, "filter_text", filter_text)
			cfg.set_value(section, "sort_column", sort_column)
			cfg.set_value(section, "sort_ascending", sort_ascending)
			cfg.set_value(section, "scroll_row", scroll_row)
			cfg.set_value(section, "scroll_horizontal", scroll_horizontal)


		static func read(cfg: ConfigFile, section: String) -> ViewState:
			var state := RegistryCacheData.ViewState.new()
			state.filter_column = cfg.get_value(section, "filter_column", state.filter_column)
			state.filter_text = cfg.get_value(section, "filter_text", state.filter_text)
			state.sort_column = cfg.get_value(section, "sort_column", state.sort_column)
			state.sort_ascending = cfg.get_value(section, "sort_ascending", state.sort_ascending)
			state.scroll_row = cfg.get_value(section, "scroll_row", state.scroll_row)
			state.scroll_horizontal = cfg.get_value(
				section,
				"scroll_horizontal",
				state.scroll_horizontal,
			)
			return state


class EditorStateData:
	const _EDITOR_STATE_VERSION := 4
	const _STATE_FILE := _BASE_DIR + "editor_state.cfg"
	const _SECTION_GENERAL := "general"
	const _SECTION_RECENT := "recent"
	const _MAX_RECENT := 10
	const _SECTION_OPENED := "opened"
	const _SECTION_LAYOUT := "layout"
	var version: int = _EDITOR_STATE_VERSION
	var recent_registry_uids: Array[String] = []
	var opened_registries: Dictionary[String, Registry] = { } # uid -> Registry
	var current_registry_uid: String = ""
	var registries_split_offset: int = -1
	var subresources_split_offset: int = 0 # From the middle, negative if higher


	func save() -> Error:
		var cfg := ConfigFile.new()
		cfg.set_value(_SECTION_GENERAL, "version", version)
		cfg.set_value(_SECTION_RECENT, "uids", recent_registry_uids.filter(RegistryIO.is_uid_valid))
		cfg.set_value(
			_SECTION_OPENED,
			"uids",
			opened_registries.keys().filter(RegistryIO.is_uid_valid),
		)
		cfg.set_value(_SECTION_OPENED, "current_uid", current_registry_uid)
		cfg.set_value(_SECTION_LAYOUT, "registries_split_offset", registries_split_offset)
		cfg.set_value(_SECTION_LAYOUT, "subresources_split_offset", subresources_split_offset)
		DirAccess.make_dir_recursive_absolute(_BASE_DIR)
		return cfg.save(_STATE_FILE)


	func save_and_reload() -> EditorStateData:
		var err := save()
		if err == OK:
			return load_or_default()
		else:
			return self


	static func load_or_default() -> EditorStateData:
		var data := EditorStateData.new()
		var cfg := ConfigFile.new()
		if cfg.load(_STATE_FILE) != OK:
			data.save()
			return data

		data.version = cfg.get_value(_SECTION_GENERAL, "version", data.version)
		var raw_recent: Array = cfg.get_value(_SECTION_RECENT, "uids", [])
		data.recent_registry_uids.assign(raw_recent.filter(RegistryIO.is_uid_valid))
		var raw_opened: Array = cfg.get_value(_SECTION_OPENED, "uids", [])
		raw_opened = raw_opened.filter(RegistryIO.is_uid_valid)
		for uid: String in raw_opened:
			var path := ResourceUID.get_id_path(ResourceUID.text_to_id(uid))
			if path.is_empty():
				continue
			var registry := ResourceLoader.load(path) as Registry
			if registry:
				data.opened_registries[uid] = registry
		data.current_registry_uid = cfg.get_value(
			_SECTION_OPENED,
			"current_uid",
			data.current_registry_uid,
		)
		data.registries_split_offset = cfg.get_value(
			_SECTION_LAYOUT,
			"registries_split_offset",
			data.registries_split_offset,
		)
		data.subresources_split_offset = cfg.get_value(
			_SECTION_LAYOUT,
			"subresources_split_offset",
			data.subresources_split_offset,
		)

		if data.version != _EDITOR_STATE_VERSION:
			EditorStateData._update_format(data, cfg)
			data.save()
		return data


	func add_recent(registry: Registry) -> void:
		var uid := Compat.path_to_uid(registry.resource_path)
		recent_registry_uids.erase(uid)
		recent_registry_uids.push_front(uid)
		if recent_registry_uids.size() > _MAX_RECENT:
			recent_registry_uids.resize(_MAX_RECENT)
		save()


	func clear_recent() -> void:
		recent_registry_uids.clear()
		save()


	func set_current_registry_uid(uid: String) -> void:
		current_registry_uid = uid
		save()


	func set_registries_split_offset(offset: int) -> void:
		registries_split_offset = offset
		save()


	func set_subresources_split_offset(offset: int) -> void:
		subresources_split_offset = offset
		save()


	static func _update_format(_data: EditorStateData, _old_cfg: ConfigFile) -> void:
		if _data.version < 2:
			# current_uid is new: its default applies.
			_data.version = 2

		if _data.version < 3:
			# registries_split_offset is new: its default applies.
			_data.version = 3

		if _data.version < 4:
			# subresources_split_offset is new: its default applies.
			_data.version = 4

		_data.version = _EDITOR_STATE_VERSION
