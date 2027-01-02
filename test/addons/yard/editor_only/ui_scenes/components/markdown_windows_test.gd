# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The windows that show Markdown: the README and the release notes.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const MarkdownLabel := Namespace.MarkdownLabel
const UpdateInstallWindow := Namespace.UpdateInstallWindow
const UpdateCheckResult := Namespace.UpdateManager.UpdateCheckResult

const COMPONENTS := "res://addons/yard/editor_only/ui_scenes/components/"
const REQUIRES_EDITOR := "The windows take their colors from the editor"


@warning_ignore("unused_parameter")
func test_the_readme_has_the_colors_of_the_script_editor(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var window := _add_window("readme_window.tscn")
	var label: MarkdownLabel = window.get_node("%MarkdownLabel")
	label.skip_lines = 0
	label.markdown_text = "```gdscript\nvar text = \"[b]\" # [i]\n```"
	await get_tree().process_frame
	_assert_script_editor_colors(label)


@warning_ignore("unused_parameter")
func test_release_notes_have_the_colors_of_the_script_editor(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var window: UpdateInstallWindow = _add_window(
		"update_install_window/update_install_window.tscn",
	)
	var release := {
		"name": "v1.0.0",
		"body": "```gd\r\nvar text = \"[b]\" # [i]\r\n```",
		"published_at": "2027-01-01T00:00:00Z",
		"author": { "login": "author" },
	}
	window.load_info(release, UpdateCheckResult.UP_TO_DATE, "1.0.0")
	await get_tree().process_frame
	_assert_script_editor_colors(window.content)


@warning_ignore("unused_parameter")
func test_images_being_downloaded_show_an_editor_icon(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var icon := EditorInterface.get_editor_theme().get_icon(&"FileDeadBigThumb", &"EditorIcons")
	var readme_window := _add_window("readme_window.tscn")
	var update_window := _add_window("update_install_window/update_install_window.tscn")
	for label: MarkdownLabel in [
		readme_window.get_node("%MarkdownLabel"),
		update_window.get_node("%Content"),
	]:
		assert_object(label.get_theme_icon(&"image_placeholder")).is_same(icon)


func _add_window(scene: String) -> Window:
	var window: Window = auto_free(load(COMPONENTS + scene).instantiate())
	add_child(window)
	return window


func _assert_script_editor_colors(label: MarkdownLabel) -> void:
	assert_str(label.get_parsed_text()).starts_with("var text = \"[b]\" # [i]")
	for token: Array in [
		["var", "keyword_color"],
		["text", "text_color"],
		["\"[lb]b[rb]\"", "string_color"],
		["# [lb]i[rb]", "comment_color"],
	]:
		var color: Color = EditorInterface.get_editor_settings().get_setting(
			"text_editor/theme/highlighting/" + token[1],
		)
		assert_str(label._converted_text).contains(
			"[color=#%s]%s[/color]" % [color.to_html(), token[0]],
		)
