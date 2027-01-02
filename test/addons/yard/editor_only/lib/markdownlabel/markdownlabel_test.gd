# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Code blocks of MarkdownLabel: their language, their background and their highlighting. Theme icon
## of the images being downloaded.

const MarkdownLabel := preload("res://addons/yard/editor_only/lib/markdownlabel/markdownlabel.gd")

const KEYWORD_COLOR := Color.RED
const STRING_COLOR := Color.GREEN
const IMAGE_URL := "https://example.com/image.png"

var _label: MarkdownLabel
var _highlighter: CodeHighlighter


func before_test() -> void:
	_highlighter = CodeHighlighter.new()
	_highlighter.add_keyword_color("var", KEYWORD_COLOR)
	_highlighter.add_color_region("\"\"\"", "\"\"\"", STRING_COLOR)
	_label = auto_free(MarkdownLabel.new())
	_label.code_highlighters = { "gd": _highlighter }
	_label.theme = Theme.new()
	add_child(_label)


func test_the_language_is_the_first_word_after_the_opening_fence() -> void:
	assert_str(_label._get_code_block_language("```gdscript")).is_equal("gdscript")
	assert_str(_label._get_code_block_language("  ~~~~ GDScript main.gd\r")).is_equal("gdscript")
	assert_str(_label._get_code_block_language("```")).is_empty()


func test_the_lines_of_a_code_block_have_the_same_length() -> void:
	# The background of a line stops where its text does, so transparent dashes fill the line.
	for language: String in ["", "gd"]:
		_label.markdown_text = "```%s\nvar items: Array[int] = [1]\n\nitems[0] = items[0]\n```" % language
		await get_tree().process_frame
		assert_array(_label.get_parsed_text().split("\n")).contains_exactly(
			[
				"var items: Array[int] = [1]",
				"---------------------------",
				"items[0] = items[0]--------",
			],
		)


func test_a_highlighter_colors_the_blocks_of_its_language() -> void:
	_label.theme.set_color(&"font_color", &"CodeEdit", Color.BLUE)
	for language: String in ["gd", "GD"]:
		var bbcode := _convert_code_block("var text", language)
		assert_str(bbcode).contains(_color("var", KEYWORD_COLOR))
		assert_str(bbcode).contains(_color("text", Color.BLUE))


func test_other_languages_are_not_highlighted() -> void:
	for language: String in ["", "python"]:
		assert_str(_convert_code_block("var text", language)).is_equal("[code]var text[/code]")


func test_a_string_on_several_lines_has_one_color() -> void:
	assert_str(_convert_code_block("\"\"\"one\nvar two\"\"\"")).contains(
		_color("var two\"\"\"", STRING_COLOR),
	)


func test_a_line_can_start_with_black_text() -> void:
	_label.theme.set_color(&"font_color", &"CodeEdit", Color.BLACK)
	assert_str(_convert_code_block("text")).contains(_color("text", Color.BLACK))


func test_a_highlighter_can_be_shared_with_a_text_edit() -> void:
	var text_edit: TextEdit = auto_free(TextEdit.new())
	text_edit.syntax_highlighter = _highlighter
	_convert_code_block("var text")
	assert_object(_highlighter.get_text_edit()).is_same(text_edit)


func test_an_image_being_downloaded_shows_the_placeholder_of_the_theme() -> void:
	# The label doesn't download an image that it has already requested.
	_label._remote_image_requests[IMAGE_URL] = null
	_label.theme.set_icon(&"image_placeholder", &"RichTextLabel", _create_icon(100))
	await _show_image()
	assert_int(_label.get_content_width()).is_equal(100)

	_label.add_theme_icon_override(&"image_placeholder", _create_icon(200))
	await _show_image()
	assert_int(_label.get_content_width()).is_equal(200)


func _convert_code_block(code: String, language := "gd") -> String:
	return _label._convert_markdown("```%s\n%s\n```" % [language, code])


func _show_image() -> void:
	_label.markdown_text = "![alt](%s)" % IMAGE_URL
	await get_tree().process_frame


func _create_icon(width: int) -> Texture2D:
	var icon := PlaceholderTexture2D.new()
	icon.size = Vector2(width, 16)
	return icon


func _color(bbcode: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(), bbcode]
