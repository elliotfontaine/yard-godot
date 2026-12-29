# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends Object

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat
const ClassUtils := Namespace.ClassUtils
const YardLogger := Namespace.YardLogger

const REGISTRY_FILE_EXTENSIONS := ["tres"]


static func create_registry_file(path: String, settings: RegistrySettings = null) -> Error:
	path = path.strip_edges()

	if path.is_empty() or not is_valid_registry_output_path(path):
		return ERR_FILE_BAD_PATH

	path = to_resource_path(path)

	if ResourceLoader.exists(path):
		return ERR_FILE_CANT_WRITE

	var registry := Registry.new()

	if settings:
		var err := _apply_settings(registry, settings)
		if err != OK:
			return err

	var save_err := ResourceSaver.save(registry, path, ResourceSaver.FLAG_CHANGE_PATH)

	if save_err != OK:
		YardLogger.error("Could not create registry file (%s)" % error_string(save_err))

	return save_err


static func get_registry_settings(registry: Registry) -> RegistrySettings:
	# TODO: Create a migration to handle the actual conversion of registry setting values.
	# This is only a temporary implementation!
	if registry._version >= 2:
		var settings := RegistrySettings.new()
		settings.version = registry._version
		settings.indexed_props = ",".join(registry._property_index.keys())
		settings.auto_rescan = registry._scan_auto
		settings.remove_unmatched = registry._scan_remove

		var scan_rulesets_count := registry._scan_rulesets.size()
		if scan_rulesets_count > 0:
			settings.default_scan_ruleset = RegistryScanRuleset.get_ruleset_from_dict(
				registry._scan_rulesets[0],
				false,
			)
			for i in scan_rulesets_count - 1:
				settings.additional_scan_rulesets.append(
					RegistryScanRuleset.get_ruleset_from_dict(registry._scan_rulesets[i + 1], true)
				)

		return settings

	else:
		# Temporary handling of old V1 properties to the V2 format
		var settings := RegistrySettings.new()
		settings.version = registry._version
		settings.indexed_props = ",".join(registry._property_index.keys())
		settings.auto_rescan = registry._scan_auto
		settings.remove_unmatched = registry._scan_remove

		var default_scan_ruleset := RegistryScanRuleset.new()
		# V1 stores an empty string when there is no restriction or no scan directory.
		if registry._class_restriction:
			default_scan_ruleset.class_restrictions = [registry._class_restriction]
		var scan_directory := _normalize_abs_path(registry._scan_directory)
		if scan_directory:
			default_scan_ruleset.scan_directories = [scan_directory]
		default_scan_ruleset.recursive_scan = registry._recursive_scan
		default_scan_ruleset.allowed_file_extensions = []
		default_scan_ruleset.scan_regex_include = registry._scan_regex_include
		default_scan_ruleset.scan_regex_exclude = registry._scan_regex_exclude

		settings.default_scan_ruleset = default_scan_ruleset
		settings.additional_scan_rulesets = []

		return settings


static func set_registry_settings(registry: Registry, settings: RegistrySettings) -> Error:
	var err := _apply_settings(registry, settings)
	if err != OK:
		return err

	var all_class_restrictions := settings.get_all_class_restrictions()
	for uid in registry.get_all_uids():
		if not does_resource_match_class_restrictions(load(uid), all_class_restrictions):
			erase_entry(registry, uid)

	return ResourceSaver.save(registry)


## add a new Resource to the Registry from a UID.
## If no string_id is given, it will use the file basename, with commas replaced by underscores.
## If the string_id is already used in the Registry, it will append a number to it.
static func add_entry(registry: Registry, uid: StringName, string_id: String = "") -> Error:
	var cache_id: int = ResourceUID.text_to_id(uid)
	if not ResourceUID.has_id(cache_id):
		return ERR_CANT_ACQUIRE_RESOURCE

	string_id = string_id.strip_edges()
	if string_id.begins_with(("uid://")) or string_id.contains(","):
		return ERR_INVALID_PARAMETER

	if uid in registry._uids_to_string_ids:
		return ERR_ALREADY_EXISTS

	var settings := get_registry_settings(registry)
	if (
		settings.has_any_class_restriction()
		and not does_resource_match_class_restrictions(
			load(uid),
			settings.get_all_class_restrictions(),
		)
	):
		return ERR_DATABASE_CANT_WRITE

	_insert_entry(registry, uid, string_id)
	return ResourceSaver.save(registry)


static func erase_entry(registry: Registry, id: StringName) -> Error:
	var uid := registry.get_uid(id)
	if not uid:
		return ERR_INVALID_PARAMETER

	_remove_entry(registry, uid)
	return ResourceSaver.save(registry)


static func duplicate_entry(registry: Registry, uid: StringName) -> Error:
	var string_id := str(registry.get_string_id(uid))
	if not string_id:
		return ERR_INVALID_PARAMETER

	if not is_uid_valid(uid):
		return ERR_CANT_ACQUIRE_RESOURCE

	var path := Compat.uid_to_path(uid)
	if not ResourceLoader.exists(path):
		return ERR_FILE_NOT_FOUND

	var dir := path.get_base_dir()
	var ext := path.get_extension()

	var base_string_id := _strip_index_suffix(string_id).replace(",", "_")
	var n := 2
	var new_string_id: String
	var new_path: String
	while true:
		new_string_id = base_string_id + "_" + str(n)
		new_path = dir.path_join(new_string_id + "." + ext)
		if not registry.has_string_id(new_string_id) and not ResourceLoader.exists(new_path):
			break
		n += 1

	var new_res := load(path).duplicate()
	var save_status := ResourceSaver.save(new_res, new_path)
	if save_status != OK:
		return save_status

	return add_entry(registry, Compat.path_to_uid(new_path), new_string_id)


static func rename_entry(registry: Registry, id: StringName, new_string_id: StringName) -> Error:
	var uid := registry.get_uid(id)
	if not uid:
		return ERR_INVALID_PARAMETER

	if new_string_id.contains(","):
		YardLogger.error(
			"Rename Error: '%s' is not a valid String ID, as it contains a comma." % new_string_id
		)
		return ERR_INVALID_PARAMETER

	registry._string_ids_to_uids.erase(id)
	var unique_new_string_id := _make_string_id_unique(registry, new_string_id.strip_edges())
	registry._string_ids_to_uids[unique_new_string_id] = uid
	registry._uids_to_string_ids[uid] = unique_new_string_id
	return ResourceSaver.save(registry)


static func change_entry_uid(registry: Registry, id: StringName, new_uid: StringName) -> Error:
	var old_uid := registry.get_uid(id)
	if not old_uid:
		return ERR_INVALID_PARAMETER

	var string_id := registry.get_string_id(old_uid)
	if not is_uid_valid(new_uid):
		YardLogger.error(
			"UID Change Error: You can't use %s for '%s', as it isn't the UID of a resource."
			% [new_uid, string_id],
		)
		return ERR_CANT_ACQUIRE_RESOURCE

	if registry.has_uid(new_uid):
		var already_there_string_id := registry.get_string_id(new_uid)
		YardLogger.error(
			"UID Change Error: You can't use %s for '%s', as it's already in the registry as '%s'"
			% [new_uid, string_id, already_there_string_id],
		)
		return ERR_INVALID_PARAMETER

	var settings := get_registry_settings(registry)

	if settings.has_any_class_restriction():
		var all_class_restrictions := settings.get_all_class_restrictions()
		if not does_resource_match_class_restrictions(load(new_uid), all_class_restrictions):
			YardLogger.error(
				"UID Change Error: The associated resource '%s' doesn't match the registry class restriction (%s)."
				% [Compat.uid_to_path(new_uid).get_file(), ",".join(all_class_restrictions)],
			)
			return ERR_INVALID_PARAMETER

	registry._uids_to_string_ids.erase(old_uid)
	registry._uids_to_string_ids[new_uid] = string_id
	registry._string_ids_to_uids[string_id] = new_uid
	return ResourceSaver.save(registry)


## Adds the resources matching the scan rulesets, removes the unmatched entries if the registry
## asks for it, and saves the registry once if anything changed.[br][br]
##
## Returns the number of entries [code]"added"[/code] and [code]"removed"[/code], or an empty
## dictionary if the registry has no scan directory or one of them does not exist.
static func sync_from_scan_directories(registry: Registry) -> Dictionary[String, int]:
	var settings := get_registry_settings(registry)
	var all_scan_dirs := settings.get_all_scan_directories()
	if all_scan_dirs.is_empty():
		return { }
	# Validate before applying new settings
	for scan_dir in all_scan_dirs:
		if not scan_dir or not DirAccess.dir_exists_absolute(scan_dir):
			return { }

	var n_added := 0
	var n_removed := 0
	var first_added := ""
	var first_removed := ""
	var scanned_uids := { }

	var _log := func(action: String, prep: String, n: int, first: String) -> void:
		if n == 1:
			YardLogger.info(
				"%s %s %s %s."
				% [action.capitalize(), first, prep, registry.resource_path.get_file()],
			)
		elif n > 1:
			YardLogger.info(
				"%s %s and %d more entr%s %s %s."
				% [
					action.capitalize(),
					first,
					n - 1,
					"ies" if n > 2 else "y",
					prep,
					registry.resource_path.get_file(),
				],
			)

	# Add. The registry is saved once at the end: saving after each entry makes big scans quadratic.
	for scan_ruleset in settings.get_compiled_rulesets():
		for scan_dir in scan_ruleset.scan_directories:
			for path in dir_get_matching_resource_paths(scan_dir, scan_ruleset, scan_dir):
				var uid := StringName(Compat.path_to_uid(path))
				scanned_uids[uid] = true
				# The scan has already checked the class restrictions.
				if is_uid_valid(uid) and not registry._uids_to_string_ids.has(uid):
					_insert_entry(registry, uid)
					n_added += 1
					if n_added == 1:
						first_added = registry.get_string_id(uid)

	_log.call("added", "to", n_added, first_added)

	# Remove
	if registry._scan_remove:
		for uid in registry.get_all_uids():
			if scanned_uids.has(uid):
				continue
			n_removed += 1
			if n_removed == 1:
				first_removed = registry.get_string_id(uid)
			_remove_entry(registry, uid)

		_log.call("removed", "from", n_removed, first_removed)

	if n_added or n_removed:
		var save_error := ResourceSaver.save(registry)
		if save_error != OK:
			YardLogger.error(
				"Could not save %s (%s)."
				% [registry.resource_path.get_file(), error_string(save_error)],
			)

	return { "added": n_added, "removed": n_removed }


## Rebuilds the property index by loading every registered resource and reading
## the currently indexed properties.[br][br]
##
## This is a blocking operation — it loads all resources synchronously.
## Only properties already registered via [method add_indexed_property] are indexed.
## Entries whose resource cannot be loaded are skipped.
static func rebuild_property_index(registry: Registry) -> Error:
	# Clear existing values while keeping registered property keys
	for property: StringName in registry._property_index:
		registry._property_index[property] = { }

	for uid: StringName in registry.get_all_uids():
		if not is_uid_valid(uid):
			continue
		var res := load(uid)
		if res == null:
			continue
		var string_id := registry.get_string_id(uid)
		for property: StringName in registry._property_index.keys():
			var value: Variant = _resolve_property_path(res, property)
			if value == null:
				continue
			if not registry._property_index[property].has(value):
				registry._property_index[property][value] = { }
			registry._property_index[property][value][string_id] = true

	return ResourceSaver.save(registry)


## Returns the string IDs of [param registry] ordered by the value of an indexed property.[br][br]
##
## [param sort_spec] is a property name, prefixed with [code]-[/code] for descending order.
## Entries sharing a value keep their registry order, and entries without an indexed value
## come last. An empty or non-indexed [param sort_spec] returns the registry order.
static func get_string_ids_sorted_by(registry: Registry, sort_spec: String) -> Array[StringName]:
	var all_string_ids := registry.get_all_string_ids()
	if sort_spec.is_empty():
		return all_string_ids

	var property := StringName(sort_spec.trim_prefix("-"))
	if not registry.is_property_indexed(property):
		YardLogger.warn(
			"Cannot sort by '%s': property is not indexed in %s."
			% [property, registry.resource_path.get_file()]
		)
		return all_string_ids

	var value_map: Dictionary = registry._property_index[property]
	var values: Array = value_map.keys()
	values.sort_custom(_is_index_value_less)
	if sort_spec.begins_with("-"):
		values.reverse()

	# One bucket per value rank, plus a last one for entries without an indexed value.
	var rank_by_string_id: Dictionary[StringName, int] = { }
	for rank in range(values.size()):
		for string_id: StringName in value_map[values[rank]]:
			rank_by_string_id[string_id] = rank
	var buckets: Array[Array] = []
	for rank in range(values.size() + 1):
		buckets.append([])
	for string_id in all_string_ids:
		buckets[rank_by_string_id.get(string_id, values.size())].append(string_id)

	var sorted_string_ids: Array[StringName] = []
	for bucket in buckets:
		sorted_string_ids.append_array(bucket)
	return sorted_string_ids


## NOTE: Only one of the ruleset's scan directories can be checked at a time! When multiple are
## defined, they should be iterated through in a parent scope.
static func dir_has_matching_resource(
	path: String,
	scan_ruleset: RegistryScanRuleset,
	base_scan_dir: String,
	ignore_scan_filters: bool = false,
	compiled_re_in: RegEx = null,
	compiled_re_ex: RegEx = null,
) -> bool:
	var recursive := scan_ruleset.recursive_scan
	var re_include := (
		compiled_re_in
		if compiled_re_in
		else _compile_regex(scan_ruleset.scan_regex_include)
	)
	var re_exclude := (
		compiled_re_ex
		if compiled_re_ex
		else _compile_regex(scan_ruleset.scan_regex_exclude)
	)
	var dir := DirAccess.open(path)
	if dir == null:
		return false

	dir.list_dir_begin()
	var next: String = dir.get_next()

	while next != "":
		var abs_next_path: String = dir.get_current_dir().path_join(next)
		var rel_next_path := abs_next_path.replace(base_scan_dir + "/", "")

		if (
			recursive and dir.current_is_dir()
			and (ignore_scan_filters or _path_passes_scan_filters(rel_next_path, null, re_exclude))
		):
			if dir_has_matching_resource(
				abs_next_path,
				scan_ruleset,
				base_scan_dir,
				ignore_scan_filters,
				re_include,
				re_exclude,
			):
				dir.list_dir_end()
				return true
		elif (
			ResourceLoader.exists(abs_next_path)
			and (
				ignore_scan_filters
				or _path_passes_scan_filters(
					rel_next_path,
					re_include,
					re_exclude,
					scan_ruleset.allowed_file_extensions,
				)
			)
		):
			var res := load(abs_next_path)
			if does_resource_match_class_restrictions(res, scan_ruleset.class_restrictions):
				dir.list_dir_end()
				return true

		next = dir.get_next()
	return false


## Returns the paths of the resources of [param path] that match [param scan_ruleset]. Files are
## loaded only to check the ruleset's class restrictions.[br][br]
##
## NOTE: Only one of the ruleset's scan directories can be checked at a time! When multiple are
## defined, they should be iterated through in a parent scope.
static func dir_get_matching_resource_paths(
	path: String,
	scan_ruleset: RegistryScanRuleset,
	base_scan_dir: String,
	ignore_scan_filters: bool = false,
	compiled_re_in: RegEx = null,
	compiled_re_ex: RegEx = null,
) -> PackedStringArray:
	var recursive := scan_ruleset.recursive_scan
	var re_include := _compile_regex(scan_ruleset.scan_regex_include) if not compiled_re_in else compiled_re_in
	var re_exclude := _compile_regex(scan_ruleset.scan_regex_exclude) if not compiled_re_ex else compiled_re_ex
	var dir := DirAccess.open(path)
	if not path or not dir:
		return []

	dir.list_dir_begin()
	var next: String = dir.get_next()
	var matching_paths := PackedStringArray()

	while next != "":
		var abs_next_path: String = dir.get_current_dir().path_join(next)
		var rel_next_path := abs_next_path.replace(base_scan_dir, "")
		if rel_next_path.begins_with("/"):
			rel_next_path = rel_next_path.substr(1)

		# Do not match the include pattern against directories, as it's a partial path. Only match on leaf (file) paths.
		if (
			recursive and dir.current_is_dir()
			and (ignore_scan_filters or _path_passes_scan_filters(rel_next_path, null, re_exclude))
		):
			matching_paths += dir_get_matching_resource_paths(
				abs_next_path,
				scan_ruleset,
				base_scan_dir,
				ignore_scan_filters,
				re_include,
				re_exclude,
			)
		elif (
			ResourceLoader.exists(abs_next_path)
			and (
				ignore_scan_filters
				or _path_passes_scan_filters(
					rel_next_path,
					re_include,
					re_exclude,
					scan_ruleset.allowed_file_extensions,
				)
			)
		):
			if (
				scan_ruleset.class_restrictions.is_empty()
				or does_resource_match_class_restrictions(
					load(abs_next_path),
					scan_ruleset.class_restrictions,
				)
			):
				matching_paths.append(abs_next_path)

		next = dir.get_next()

	dir.list_dir_end()
	return matching_paths


static func is_valid_registry_output_path(path: String) -> bool:
	path = path.strip_edges()
	if path.is_empty():
		return false

	if path.begins_with("res://"):
		path = path.trim_prefix("res://")

	var dir_rel := path.get_base_dir()
	var file := path.get_file()

	if file.is_empty() or not file.is_valid_filename():
		return false

	var dir_abs := "res://" + dir_rel
	return DirAccess.dir_exists_absolute(dir_abs)


## Returns [param path] with the [code]res://[/code] prefix. A path without it is relative to
## [code]res://[/code], as [method is_valid_registry_output_path] reads it.
static func to_resource_path(path: String) -> String:
	path = path.strip_edges()
	if path.begins_with("res://"):
		return path
	return "res://" + path


## Returns true if [param res] matches the defined [class_restrictions].
## Handles native classes, named scripts (class_name), and unnamed scripts (quoted path).
## Subclasses of the class restrictions are accepted.
static func does_resource_match_class_restrictions(
	res: Resource,
	class_restrictions: Array[StringName],
) -> bool:
	if res == null:
		return false

	if class_restrictions.is_empty():
		return true

	for class_restriction in class_restrictions:
		if is_quoted_string(class_restriction):
			var restriction_script_path := unquote(class_restriction)
			var resource_script: Script = res.get_script()
			if not resource_script or not ResourceLoader.exists(restriction_script_path):
				continue

			var restriction_script := load(restriction_script_path) as Script
			if not restriction_script:
				continue

			if restriction_script in ClassUtils.get_script_inheritance_list(resource_script, true):
				return true

		elif ClassUtils.is_class_of(res, class_restriction):
			return true

	return false


## Returns true if [param class_string] names a valid Resource subclass.[br]
## Accepts native class names, script class_names, and quoted script paths.
static func is_resource_class_string(class_string: String) -> bool:
	class_string = class_string.strip_edges()
	if class_string.is_empty():
		return false

	if is_quoted_string(class_string):
		var path := unquote(class_string)
		if not ResourceLoader.exists(path):
			return false
		var script := load(path) as Script
		if script == null:
			return false
		return ClassUtils.is_class_of(script, "Resource")
	else:
		return ClassUtils.is_class_of(class_string, "Resource")


static func is_uid_valid(uid: String) -> bool:
	return ResourceUID.has_id(ResourceUID.text_to_id(uid))


static func is_valid_regex_pattern(pattern: String) -> bool:
	if pattern.is_empty():
		return true
	var re := RegEx.new()
	return re.compile(pattern, false) == OK


## Returns true if [param string] is wrapped in matching single or double quotes.
static func is_quoted_string(string: String) -> bool:
	if string.length() < 2:
		return false
	var first := string[0]
	var last := string[-1]
	return (first == "\"" and last == "\"") or (first == "'" and last == "'")


static func would_erase_entries(registry: Registry, new_scan_settings: RegistrySettings) -> bool:
	var all_class_restrictions := new_scan_settings.get_all_class_restrictions()
	for uid: StringName in registry.get_all_uids():
		if not is_uid_valid(uid):
			continue

		if not does_resource_match_class_restrictions(load(uid), all_class_restrictions):
			return true

	return false


## Strips the surrounding quotes from a quoted string.
## Call [method is_quoted_string] first to ensure the input is valid.
static func unquote(string: String) -> String:
	return string.substr(1, string.length() - 2)


static func _compile_regex(pattern: String) -> RegEx:
	if pattern.is_empty():
		return null
	return RegEx.create_from_string(pattern)


static func _path_passes_scan_filters(
	path: String,
	re_include: RegEx,
	re_exclude: RegEx,
	file_extensions_filter: Array[String] = [],
) -> bool:
	if re_include and not re_include.search(path):
		return false
	if re_exclude and re_exclude.search(path):
		return false
	if not file_extensions_filter.is_empty():
		var path_extension := path.get_extension()
		var any_file_extension_matches := false
		for file_extension in file_extensions_filter:
			if path_extension.nocasecmp_to(file_extension.trim_prefix(".")) == 0:
				any_file_extension_matches = true
				break
		if not any_file_extension_matches:
			return false
	return true


static func _apply_settings(registry: Registry, settings: RegistrySettings) -> Error:
	# Validate before applying new settings
	for class_restriction in settings.get_all_class_restrictions():
		if class_restriction and not is_resource_class_string(class_restriction):
			return ERR_DOES_NOT_EXIST

	for scan_dir in settings.get_all_scan_directories():
		if scan_dir and not DirAccess.dir_exists_absolute(scan_dir):
			return ERR_DOES_NOT_EXIST

	registry._version = settings.version
	registry._scan_auto = settings.auto_rescan
	registry._scan_remove = settings.remove_unmatched

	var scan_ruleset_dicts: Array[Dictionary] = []
	scan_ruleset_dicts.append(settings.default_scan_ruleset.to_dict(false))
	for additional_ruleset in settings.additional_scan_rulesets:
		scan_ruleset_dicts.append(additional_ruleset.to_dict(true))
	registry._scan_rulesets = scan_ruleset_dicts

	var props: Array[StringName] = []
	for p: String in settings.indexed_props.split(",", false):
		props.append(StringName(p.strip_edges()))
	_replace_indexed_properties_list(registry, props)

	return OK


## Adds [param uid] without checking it nor saving the registry. [param uid] must be valid and
## not in the registry yet. Without [param string_id], it uses the file basename.
static func _insert_entry(registry: Registry, uid: StringName, string_id: String = "") -> void:
	if not string_id:
		var path := ResourceUID.get_id_path(ResourceUID.text_to_id(uid))
		string_id = path.get_file().get_basename().replace(",", "_")

	string_id = _make_string_id_unique(registry, string_id)
	registry._uids_to_string_ids[uid] = string_id as StringName
	registry._string_ids_to_uids[string_id] = uid


## Removes [param uid] without saving the registry.
static func _remove_entry(registry: Registry, uid: StringName) -> void:
	registry._string_ids_to_uids.erase(registry.get_string_id(uid))
	registry._uids_to_string_ids.erase(uid)


static func _make_string_id_unique(registry: Registry, string_id: String) -> String:
	if not string_id in registry._string_ids_to_uids:
		return string_id
	var base := _strip_index_suffix(string_id)
	var n := 2
	while base + "_" + str(n) in registry._string_ids_to_uids:
		n += 1
	return base + "_" + str(n)


static func _strip_index_suffix(s: String) -> String:
	var regex := RegEx.new()
	regex.compile("(_\\d+)$")
	return regex.sub(s, "", true)


## Reconciles the set of indexed properties to match [param properties] exactly.[br][br]
##
## Properties in [param properties] not yet indexed are added.
## Properties currently indexed but absent from [param properties] are removed.
## Existing index data for kept properties is preserved. Call
## [method rebuild_property_index] afterwards to refresh values.
static func _replace_indexed_properties_list(
	registry: Registry,
	properties: Array[StringName],
) -> void:
	var target := { }
	for p in properties:
		target[p] = true

	for existing: StringName in registry._property_index.keys():
		if not target.has(existing):
			registry._property_index.erase(existing)

	for p in properties:
		if not registry._property_index.has(p):
			registry._property_index[p] = { }


static func _resolve_property_path(obj: Object, path: StringName) -> Variant:
	var parts := String(path).split(".", false)
	var current: Variant = obj
	for part: String in parts:
		if not current is Object:
			return null
		current = (current as Object).get(part)
		if current == null:
			return null
	return current


# Total order over index values of any type: numbers first, then strings, then everything
# else by its string form. Strings compare naturally, so "item_2" comes before "item_10".
static func _is_index_value_less(a: Variant, b: Variant) -> bool:
	var a_group := _get_index_value_sort_group(a)
	var b_group := _get_index_value_sort_group(b)
	if a_group != b_group:
		return a_group < b_group
	if a_group == 0:
		return float(a) < float(b)
	return str(a).naturalnocasecmp_to(str(b)) < 0


static func _get_index_value_sort_group(value: Variant) -> int:
	match typeof(value):
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT:
			return 0
		TYPE_STRING, TYPE_STRING_NAME:
			return 1
	return 2


static func _normalize_abs_path(path: String) -> String:
	if path.is_empty() or not path.is_absolute_path():
		return ""
	var normalized_path := path.simplify_path()
	if not normalized_path.begins_with("res://"):
		normalized_path = "res://" + normalized_path
	if not normalized_path == "res://" and normalized_path.ends_with("/"):
		normalized_path = normalized_path.substr(0, normalized_path.length() - 1)
	return normalized_path


class RegistrySettings:
	var version: int = Registry._REGISTRY_FORMAT_VERSION
	var indexed_props: String = ""
	var auto_rescan: bool = true
	var remove_unmatched: bool = true
	var default_scan_ruleset: RegistryScanRuleset = RegistryScanRuleset.new()
	var additional_scan_rulesets: Array[RegistryScanRuleset] = []


	## Apply scan property overrides on all additional rulesets, and return every ruleset in a
	## single list that can be read from without further read calculations.
	func get_compiled_rulesets() -> Array[RegistryScanRuleset]:
		var compiled_rulesets: Array[RegistryScanRuleset] = [default_scan_ruleset]
		for additional_scan_ruleset in additional_scan_rulesets:
			compiled_rulesets.append(
				additional_scan_ruleset.compile_with_overridden_properties(default_scan_ruleset)
			)
		return compiled_rulesets


	func has_any_class_restriction() -> bool:
		if not default_scan_ruleset.class_restrictions.is_empty():
			return true
		for additional_scan_ruleset in additional_scan_rulesets:
			if not additional_scan_ruleset.class_restrictions.is_empty():
				return true
		return false


	func get_all_class_restrictions() -> Array[StringName]:
		var all_class_restrictions: Array[StringName] = default_scan_ruleset \
				.class_restrictions \
				.duplicate()
		for additional_scan_ruleset in additional_scan_rulesets:
			if additional_scan_ruleset.override_properties.has(&"class_restrictions"):
				for additional_class_restriction in additional_scan_ruleset.class_restrictions:
					if not all_class_restrictions.has(additional_class_restriction):
						all_class_restrictions.append(additional_class_restriction)
		return all_class_restrictions


	func has_any_scan_directory() -> bool:
		if not default_scan_ruleset.scan_directories.is_empty():
			return true
		for additional_scan_ruleset in additional_scan_rulesets:
			if not additional_scan_ruleset.scan_directories.is_empty():
				return true
		return false


	func get_all_scan_directories() -> Array[String]:
		var all_scan_directories: Array[String] = default_scan_ruleset.scan_directories.duplicate()
		for additional_scan_ruleset in additional_scan_rulesets:
			if additional_scan_ruleset.override_properties.has(&"scan_directories"):
				for additional_scan_directory in additional_scan_ruleset.scan_directories:
					if not all_scan_directories.has(additional_scan_directory):
						all_scan_directories.append(additional_scan_directory)
		return all_scan_directories


## Defines how a scanning operation should run, including which directories should be checked & what
## restrictions to impose on them.
class RegistryScanRuleset:
	const RULESET_PROPERTY_KEYS: Array[StringName] = [
		&"class_restrictions",
		&"scan_directories",
		&"recursive_scan",
		&"allowed_file_extensions",
		&"scan_regex_include",
		&"scan_regex_exclude",
	]

	var class_restrictions: Array[StringName] = []
	var scan_directories: Array[String] = []
	var recursive_scan: bool = false
	var allowed_file_extensions: Array[String] = []
	var scan_regex_include: String = ""
	var scan_regex_exclude: String = ""
	## Only relevant for non-default scan rulesets - defines which of these scan properties should
	## actually be used vs. which should be inherited from the default settings.
	var override_properties: Array[StringName] = []


	## Determine whether two rulesets match. For either ruleset, a default 'fallback' ruleset can be
	## optionally specified, implying that this is an additional ruleset that should only compare
	## its overridden properties rather than all properties.
	func matches_other_ruleset(
		other_ruleset: RegistryScanRuleset,
		default_ruleset: RegistryScanRuleset = null,
		other_default_ruleset: RegistryScanRuleset = null,
	) -> bool:
		for property_key in RULESET_PROPERTY_KEYS:
			var our_value: Variant = (
				self[property_key]
				if default_ruleset == null or self.override_properties.has(property_key)
				else default_ruleset[property_key]
			)
			var their_value: Variant = (
				other_ruleset[property_key]
				if other_default_ruleset == null
				or other_ruleset.override_properties.has(property_key)
				else other_default_ruleset[property_key]
			)
			if our_value != their_value:
				return false

		return true


	## Make a copy of this ruleset with compiled rules taken overridden fields + non-overridden ones from the default ruleset.
	## Only applicable for non-default rulesets.
	func compile_with_overridden_properties(
		default_ruleset: RegistryScanRuleset
	) -> RegistryScanRuleset:
		var compiled_ruleset := RegistryScanRuleset.new()
		for property_key in RULESET_PROPERTY_KEYS:
			compiled_ruleset[property_key] = (
				self[property_key]
				if override_properties.has(property_key)
				else default_ruleset[property_key]
			)
		return compiled_ruleset


	## Convert this ruleset to a dictionary format (usually to store to a resource file).
	func to_dict(is_additional_ruleset: bool) -> Dictionary:
		var dict := { }
		for property_key in RULESET_PROPERTY_KEYS:
			if not is_additional_ruleset or property_key in override_properties:
				dict[property_key] = self[property_key]
		return dict


	## Generate a ruleset from a dictionary (usually stored to a resource file).
	static func get_ruleset_from_dict(
		dict: Dictionary,
		is_additional_ruleset: bool,
	) -> RegistryScanRuleset:
		var new_ruleset := RegistryScanRuleset.new()
		for property_key in RULESET_PROPERTY_KEYS:
			if dict.has(property_key):
				# TODO: Should we account for mismatched types here?
				new_ruleset[property_key] = dict[property_key]
				if is_additional_ruleset:
					new_ruleset.override_properties.append(property_key)
		return new_ruleset


## A [constant Registry.PROPERTY_HINT_CUSTOM] hint string: comma-separated positional values,
## then named [code]key=value[/code] options.
class CustomHint:
	## [code]res://[/code] or [code]uid://[/code] path to the registry, empty if the hint string
	## has no valid one.
	var registry_path: String = ""
	## Only suggests the string IDs: the value can also be empty or custom.
	var suggestion: bool = false
	## Indexed property ordering the string IDs, see [method RegistryIO.get_string_ids_sorted_by].
	var sort: String = ""
	## Side of a dictionary holding string IDs: [code]"keys"[/code], [code]"values"[/code],
	## [code]"both"[/code], or empty for the default side.
	var dict_side: String = ""


	static func parse(hint_string: String) -> CustomHint:
		var custom_hint := CustomHint.new()
		var positional := PackedStringArray()
		for token: String in hint_string.split(","):
			token = token.strip_edges()
			var separator := token.find("=")
			if separator == -1:
				positional.append(token)
				continue
			var key := token.left(separator).strip_edges()
			var value := token.substr(separator + 1).strip_edges()
			if key == "sort":
				custom_hint.sort = value
			elif key == "dict":
				if value in ["keys", "values", "both"]:
					custom_hint.dict_side = value
				else:
					YardLogger.warn(
						"Unknown value '%s' for option 'dict' in hint string \"%s\". Expected 'keys', 'values' or 'both'."
						% [value, hint_string]
					)
			else:
				YardLogger.warn("Unknown option '%s' in hint string \"%s\"." % [key, hint_string])

		var path := positional[0] if not positional.is_empty() else ""
		if not (path.begins_with("res://") or path.begins_with("uid://")):
			YardLogger.error(
				"Invalid registry path '%s' in hint string \"%s\". Expected a path starting with 'res://' or 'uid://'."
				% [path, hint_string]
			)
		elif not ResourceLoader.exists(path):
			YardLogger.error(
				"Invalid registry path '%s' in hint string \"%s\". No resource exists at this path."
				% [path, hint_string]
			)
		else:
			custom_hint.registry_path = path
		if positional.size() > 1:
			custom_hint.suggestion = positional[1] == "true"
			if positional[1] not in ["true", "false"]:
				YardLogger.warn(
					"Unknown value '%s' for option 'suggestion' in hint string \"%s\". Expected true or false."
					% [positional[1], hint_string]
				)
		if positional.size() > 2 and positional[2] == "false":
			YardLogger.warn(
				"The allow_duplicates option in hint string \"%s\" is no longer supported: duplicate string IDs are allowed."
				% hint_string
			)
		return custom_hint


	## Returns the registry at [member registry_path], or [code]null[/code] if there is none.
	func load_registry() -> Registry:
		if registry_path.is_empty():
			return null
		return load(registry_path) as Registry
