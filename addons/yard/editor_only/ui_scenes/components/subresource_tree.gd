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

var registry_table_view: RegistryTableView:
	set(new):
		registry_table_view = new
		registry_table_view.subresource_tree_changed.connect(_queue_update)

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
	_add_children(create_item(), registry_table_view.subresource_tree)
	set_block_signals(false)
	if get_selected() and get_selected().get_metadata(0) != previous_path:
		# Another part of the view opened this level, so its item may be out of sight.
		scroll_to_item(get_selected())


func _add_children(item: TreeItem, nodes: Array[Dictionary]) -> void:
	for node: Dictionary in nodes:
		var path: Array[StringName] = node[&"path"]
		var property: Dictionary = node[&"property"]
		var child := item.create_child()
		child.set_text(0, "%s (%d)" % [String(property[&"name"]).capitalize(), node[&"count"]])
		child.set_icon(0, _get_property_icon(property))
		child.set_metadata(0, path)
		child.collapsed = not registry_table_view.current_cache_data.is_path_expanded(path)
		if path == registry_table_view.get_subresource_path():
			child.select(0)
		_add_children(child, node[&"children"])


static func _get_property_icon(property: Dictionary) -> Texture2D:
	var hint_string: String = property[&"hint_string"]
	# "24/17:GdmEvolution" for an Array, whose own icon would say nothing of its elements.
	var resource_class := hint_string.get_slice(":", 1) if ":" in hint_string else hint_string
	return AnyIcon.get_class_icon(resource_class, &"Resource")


func _on_item_selected() -> void:
	registry_table_view.show_subresource_path(get_selected().get_metadata(0))


func _on_item_collapsed(item: TreeItem) -> void:
	registry_table_view.set_subresources_expanded(item.get_metadata(0), not item.collapsed)
