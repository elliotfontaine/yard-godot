# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends EditorContextMenuPlugin

var callback: Callable


func _init(callback_p: Callable) -> void:
	callback = callback_p
	# Objects outside the scene tree translate through the main domain, but plugin.gd adds
	# YARD's translations to the editor's.
	set_translation_domain(&"godot.editor")


func _popup_menu(paths: PackedStringArray) -> void:
	if paths.is_empty():
		add_context_menu_item(tr("New Registry File..."), callback, _get_registry_icon())
	else:
		add_context_menu_item(tr("Registry File..."), callback, _get_registry_icon())


func _get_registry_icon() -> Texture2D:
	return preload("res://addons/yard/editor_only/assets/yard.svg")
