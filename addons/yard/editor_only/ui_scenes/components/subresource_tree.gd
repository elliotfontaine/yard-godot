# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends Tree
## Lists the properties that hold sub-resources in the registry of a RegistryTableView, which
## shows the sub-resources of the one selected, or the entries if none is. Hidden when there is
## nothing to list.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const AnyIcon := Namespace.AnyIcon
const EditorThemeUtils := Namespace.EditorThemeUtils
const RegistryTableView := Namespace.RegistryTableView
const YardFuzzySearch := Namespace.YardFuzzySearch
const FuzzySearchResult := YardFuzzySearch.FuzzySearchResult

var registry_table_view: RegistryTableView:
	set(new):
		registry_table_view = new
		registry_table_view.subresource_tree_changed.connect(_queue_update)

## Only the properties whose name matches this text are listed, collapsed or not, with those that
## lead to them.
var filter_text: String = "":
	set(new):
		filter_text = new.strip_edges()
		registry_table_view.is_subresource_tree_complete = not filter_text.is_empty()
		_queue_update()

var _is_update_queued := false


func _ready() -> void:
	if EditorThemeUtils.is_in_edited_scene(self):
		return

	hide_root = true # It would only repeat the registry selected in the list above.
	item_selected.connect(_on_item_selected)
	item_collapsed.connect(_on_item_collapsed)
	add_theme_constant_override(&"icon_max_width", EditorThemeUtils.class_icon_size)


# Deferred, as a Tree can't be cleared while it handles the click that selects an item.
func _queue_update() -> void:
	if _is_update_queued:
		return
	_is_update_queued = true
	_update.call_deferred()


func _update() -> void:
	_is_update_queued = false
	var previous_path: Variant = get_selected().get_metadata(0) if get_selected() else null
	# Not while the signals are blocked: the container needs them to give the space to the list.
	visible = not registry_table_view.subresource_tree.is_empty()
	set_block_signals(true)
	clear()
	var nodes := registry_table_view.subresource_tree
	if filter_text.is_empty():
		_add_children(create_item(), nodes)
	else:
		_add_matching_children(create_item(), nodes, _search_labels(nodes))
	set_block_signals(false)
	if get_selected() and get_selected().get_metadata(0) != previous_path:
		# Another part of the view opened this level, so its item may be out of sight.
		scroll_to_item(get_selected())


func _add_children(item: TreeItem, nodes: Array[Dictionary]) -> void:
	for node: Dictionary in nodes:
		var child := _add_child(item, node)
		child.collapsed = not registry_table_view.current_cache_data.is_path_expanded(node[&"path"])
		_add_children(child, node[&"children"])


func _add_matching_children(
	item: TreeItem,
	nodes: Array[Dictionary],
	matching_labels: Dictionary[String, bool],
) -> void:
	for node: Dictionary in nodes:
		var child := _add_child(item, node)
		_add_matching_children(child, node[&"children"], matching_labels)
		if matching_labels.has(_get_label(node)):
			continue
		if child.get_child_count() == 0:
			child.free()
		else:
			# Only there to lead to the others.
			child.set_custom_color(0, get_theme_color(&"font_disabled_color", &"Editor"))


func _add_child(item: TreeItem, node: Dictionary) -> TreeItem:
	var child := item.create_child()
	child.set_text(0, "%s (%d)" % [_get_label(node), node[&"count"]])
	child.set_icon(0, _get_property_icon(node[&"property"]))
	child.set_metadata(0, node[&"path"])
	if node[&"path"] == registry_table_view.get_subresource_path():
		child.select(0)
	return child


# The same search as in the list of registries.
func _search_labels(nodes: Array[Dictionary]) -> Dictionary[String, bool]:
	var labels: Dictionary[String, bool] = { }
	_collect_labels(nodes, labels)
	var fuzzy_search := YardFuzzySearch.new()
	fuzzy_search.set_query(filter_text)
	var results: Array[FuzzySearchResult] = []
	fuzzy_search.search_all(PackedStringArray(labels.keys()), results)
	var matching_labels: Dictionary[String, bool] = { }
	for result: FuzzySearchResult in results:
		matching_labels[result.target] = true
	return matching_labels


static func _collect_labels(nodes: Array[Dictionary], labels: Dictionary[String, bool]) -> void:
	for node: Dictionary in nodes:
		labels[_get_label(node)] = true
		_collect_labels(node[&"children"], labels)


static func _get_label(node: Dictionary) -> String:
	return String(node[&"property"][&"name"]).capitalize()


static func _get_property_icon(property: Dictionary) -> Texture2D:
	var hint_string: String = property[&"hint_string"]
	# "24/17:GdmEvolution" for an Array, whose own icon would say nothing of its elements.
	var resource_class := hint_string.get_slice(":", 1) if ":" in hint_string else hint_string
	return AnyIcon.get_class_icon(resource_class, &"Resource")


func _on_item_selected() -> void:
	registry_table_view.show_subresource_path(get_selected().get_metadata(0))


func _on_item_collapsed(item: TreeItem) -> void:
	if not filter_text.is_empty():
		return # A search unfolds everything: it changes nothing to what the user unfolded.
	registry_table_view.set_subresources_expanded(item.get_metadata(0), not item.collapsed)
