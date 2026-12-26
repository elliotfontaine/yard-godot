# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The table is a standalone library: its scripts name nothing of YARD or of the editor, so that
## the folder can be copied to another project and run in a game.

const LIBRARY_FOLDER := "res://addons/yard/editor_only/lib/data_table/"
const FORBIDDEN_PATTERNS: Array[String] = [
	# The scripts preload each other by paths relative to their folder, and stay inside it.
	"res://",
	"\\.\\./",
	# EditorInterface, EditorIcons...: the editor isn't there in a game.
	"\\bEditor[A-Z]\\w*",
	"(?i)\\byard\\w*",
	"\\b(Registry\\w*|Namespace|ClassUtils|Compat|AnyIcon)\\b",
]


func test_the_scripts_name_nothing_of_yard_or_of_the_editor() -> void:
	var expressions: Array[RegEx] = []
	for pattern: String in FORBIDDEN_PATTERNS:
		expressions.append(RegEx.create_from_string(pattern))
	var script_names := _get_script_names()
	assert_array(script_names).contains([
		"data_table.gd",
		"data_table_column.gd",
		"data_table_text_column.gd",
		"data_table_texture_column.gd",
	])

	var violations: Array[String] = []
	for script_name: String in script_names:
		var lines := FileAccess.get_file_as_string(LIBRARY_FOLDER + script_name).split("\n")
		for line_idx: int in lines.size():
			var line := lines[line_idx]
			# The license header names the authors of YARD.
			if line.begins_with("# SPDX-"):
				continue
			for expression: RegEx in expressions:
				var found := expression.search(line)
				if found:
					violations.append(
						"%s:%d: %s" % [script_name, line_idx + 1, found.get_string()],
					)
	assert_array(violations).is_empty()


func _get_script_names() -> Array[String]:
	var script_names: Array[String] = []
	for file_name: String in DirAccess.get_files_at(LIBRARY_FOLDER):
		if file_name.get_extension() == "gd":
			script_names.append(file_name)
	return script_names
