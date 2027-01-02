# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Each folder of lib/ is a standalone library: its scripts name nothing of YARD or of the editor,
## so that the folder can be copied to another project and run in a game.

const LIB_FOLDER := "res://addons/yard/editor_only/lib/"
const FORBIDDEN_PATTERNS: Array[String] = [
	# The scripts preload each other by paths relative to their folder, and stay inside it.
	"res://",
	"\\.\\./",
	# EditorInterface, EditorIcons, the "Editor" theme type...: the editor isn't there in a game.
	"\\bEditor[A-Z]\\w*",
	"\"Editor\"",
	"\\bGDScriptSyntaxHighlighter\\b",
	"(?i)\\byard\\w*",
	"\\b(Registry\\w*|Namespace|ClassUtils|Compat|AnyIcon)\\b",
]


func test_the_scripts_name_nothing_of_yard_or_of_the_editor() -> void:
	var expressions: Array[RegEx] = []
	for pattern: String in FORBIDDEN_PATTERNS:
		expressions.append(RegEx.create_from_string(pattern))
	var script_paths := _get_script_paths()
	assert_array(script_paths).contains([
		"data_table/data_table.gd",
		"data_table/data_table_column.gd",
		"data_table/data_table_text_column.gd",
		"data_table/data_table_texture_column.gd",
		"markdownlabel/markdownlabel.gd",
	])

	var violations: Array[String] = []
	for script_path: String in script_paths:
		var lines := FileAccess.get_file_as_string(LIB_FOLDER + script_path).split("\n")
		for line_idx: int in lines.size():
			var line := lines[line_idx]
			# The license header names the authors of YARD.
			if line.begins_with("# SPDX-"):
				continue
			for expression: RegEx in expressions:
				var found := expression.search(line)
				if found:
					violations.append(
						"%s:%d: %s" % [script_path, line_idx + 1, found.get_string()],
					)
	assert_array(violations).is_empty()


func _get_script_paths() -> Array[String]:
	var script_paths: Array[String] = []
	for library: String in DirAccess.get_directories_at(LIB_FOLDER):
		for file_name: String in DirAccess.get_files_at(LIB_FOLDER + library):
			if file_name.get_extension() == "gd":
				script_paths.append(library.path_join(file_name))
	return script_paths
