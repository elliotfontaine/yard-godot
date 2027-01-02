# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends AcceptDialog

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const MarkdownLabel := Namespace.MarkdownLabel

const README_PATH := "res://addons/yard/README.md"

@onready var markdown_label: MarkdownLabel = %MarkdownLabel


func _ready() -> void:
	if Engine.is_editor_hint() and not EditorInterface.get_edited_scene_root() == self:
		var mono: Font = get_theme_font(&"font", &"CodeEdit")
		markdown_label.add_theme_font_override(&"mono_font", mono)
		markdown_label.add_theme_color_override(
			&"table_even_row_bg",
			get_theme_color(&"prop_section", &"Editor"),
		)
		markdown_label.add_theme_color_override(
			&"table_odd_row_bg",
			get_theme_color(&"separator_color", &"Editor"),
		)
		markdown_label.add_theme_icon_override(
			&"image_placeholder",
			get_theme_icon(&"FileDeadBigThumb", &"EditorIcons"),
		)

		markdown_label.h2.font_color = get_theme_color(&"accent_color", &"Editor")
		markdown_label.h3.font_color = get_theme_color(&"font_focus_color", &"Editor")

		markdown_label.code_color = get_theme_color(&"warning_color", &"Editor")
		markdown_label.code_background_color = get_theme_color(&"background", &"Editor")
		var highlighter := GDScriptSyntaxHighlighter.new()
		markdown_label.code_highlighters = { "gdscript": highlighter, "gd": highlighter }

		markdown_label.skip_lines = 28 # Ignore up to "# Overview" title
		markdown_label.display_file(README_PATH)
