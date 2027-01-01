# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Thumbnail columns: the cache of thumbnails, resource labels and keys, and the file dialog of
## path columns.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const DataTable := Namespace.DataTable
const DataTableColumn := Namespace.DataTableColumn
const PropertyColumn := Namespace.PropertyColumn
const ThumbnailColumn := Namespace.ThumbnailColumn
const ResourceColumn := Namespace.ResourceColumn
const PathColumn := Namespace.PathColumn

const REQUIRES_EDITOR := "Requires the editor: run test/tools/run_tests_in_editor.gd"

var _table: DataTable
var _edits: Array = []


## Records the columns whose cells are drawn.
class RecordedThumbnailColumn extends ThumbnailColumn:
	var drawn_columns: Array[StringName]


	func _draw_cell(_canvas: CanvasItem, _rect: Rect2, _row: StringName, _value: Variant) -> void:
		drawn_columns.append(id)


func _path_column(hint: PropertyHint, hint_string: String = "") -> PathColumn:
	var column := PathColumn.new(&"column", "", TYPE_STRING)
	column.property_hint = hint
	column.hint_string = hint_string
	return column


## Shows [param column] in a table whose only row holds [param value], and edits that cell.
## Returns the editor. The edits are appended to [member _edits].
func _edit(column: PropertyColumn, value: Variant) -> Node:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	var columns: Array[DataTableColumn] = [column]
	_table.columns = columns
	_table.set_rows({ &"row": { column.id: value } })
	_edits = []
	_table.cells_edited.connect(
		func(edits: Array[Dictionary], _refused: Array[Dictionary]) -> void:
			for edit in edits:
				_edits.append([edit.old_value, edit.new_value])
	)
	_table.edit_cell(&"row", column.id)
	return _table._editor


#region Thumbnails

func test_thumbnails_are_kept_until_the_cache_is_updated() -> void:
	var column := ThumbnailColumn.new(&"column")
	var texture := PlaceholderTexture2D.new()
	column._on_thumbnail_ready("res://icon.png", null, texture, { &"class": &"Texture2D" })
	assert_object(column.get_thumbnail("res://icon.png")).is_same(texture)
	column.update_cache()
	assert_dict(column._thumbnails).is_empty()


func test_a_new_thumbnail_redraws_only_its_column() -> void:
	var drawn_columns: Array[StringName] = []
	var columns: Array[DataTableColumn] = []
	for id: StringName in [&"thumbnail", &"other"]:
		var column := RecordedThumbnailColumn.new(id)
		column.drawn_columns = drawn_columns
		columns.append(column)
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	_table.columns = columns
	_table.set_rows({ &"row": { &"thumbnail": "", &"other": "" } })
	await get_tree().process_frame
	await get_tree().process_frame
	drawn_columns.clear()
	await (columns[0] as ThumbnailColumn)._on_thumbnail_ready(
		"res://icon.png",
		null,
		PlaceholderTexture2D.new(),
		{ },
	)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_array(drawn_columns).is_equal([&"thumbnail"])


func test_an_invalidated_preview_is_made_again() -> void:
	var column := ThumbnailColumn.new(&"column")
	column._on_thumbnail_ready("res://icon.png", PlaceholderTexture2D.new(), null, { })
	assert_bool(column._thumbnails.has("res://icon.png")).is_true()
	column._on_preview_invalidated("res://icon.png")
	assert_bool(column._thumbnails.has("res://icon.png")).is_false()

#endregion


#region Resources

func test_resource_label_falls_back_to_the_file_name() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_str(ResourceColumn.get_label(potion)).is_equal("potion.tres")
	var named := Gradient.new()
	named.resource_name = "Sunset"
	assert_str(ResourceColumn.get_label(named)).is_equal("Sunset")
	assert_str(ResourceColumn.get_label(Gradient.new())).is_equal("Gradient")


func test_resource_keys() -> void:
	var column := ResourceColumn.new(&"column", "", TYPE_OBJECT)
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_that(column._get_sort_key(potion)).is_equal("potion.tres")
	assert_str(column._get_filter_text(null)).is_equal("<empty>")


func test_resource_tooltip_names_the_sub_resources() -> void:
	var column := ResourceColumn.new(&"column", "", TYPE_OBJECT)
	var tooltip := column._get_tooltip(&"row", load(Fixtures.CRYPT_UID))
	assert_str(tooltip).contains('"rooms": [<YardTestRoom>, <YardTestRoom>]')
	assert_str(tooltip).contains('"reward": <shield.tres>')
	assert_str(tooltip).contains('"fog": <Gradient>')
	assert_str(tooltip).not_contains("Object(")


func test_resource_editor_shows_nothing_in_the_table() -> void:
	var column := ResourceColumn.new(&"column", "", TYPE_OBJECT)
	var editor: Node = auto_free(column._create_editor(&"row", null))
	assert_bool(editor is CanvasItem or editor is Window).is_false()

#endregion


#region Paths

func test_file_filters_come_from_the_hint_string() -> void:
	var column := _path_column(PROPERTY_HINT_FILE, "*.png, *.webp ; WebP Images,")
	assert_array(column.get_file_filters()).contains_exactly(["*.png", "*.webp ; WebP Images"])
	assert_array(_path_column(PROPERTY_HINT_FILE).get_file_filters()).is_empty()


@warning_ignore("unused_parameter")
func test_picking_a_file_commits_its_uid(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var dialog: EditorFileDialog = _edit(_path_column(PROPERTY_HINT_FILE, "*.tres"), "")
	assert_bool(dialog.visible).is_true()
	assert_int(dialog.file_mode).is_equal(EditorFileDialog.FILE_MODE_OPEN_FILE)
	assert_array(dialog.filters).contains_exactly(["*.tres"])
	var path := ResourceUID.get_id_path(ResourceUID.text_to_id(Fixtures.POTION_UID))
	dialog.file_selected.emit(path)
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_equal([["", String(Fixtures.POTION_UID)]])


@warning_ignore("unused_parameter")
func test_picking_a_directory_commits_its_path_with_a_trailing_slash(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var dialog: EditorFileDialog = _edit(_path_column(PROPERTY_HINT_DIR), "")
	assert_int(dialog.file_mode).is_equal(EditorFileDialog.FILE_MODE_OPEN_DIR)
	dialog.dir_selected.emit(Fixtures.ITEMS_DIR)
	assert_array(_edits).is_equal([["", Fixtures.ITEMS_DIR + "/"]])


func test_cell_paths_are_uids_for_files_only() -> void:
	var potion_path := ResourceUID.get_id_path(ResourceUID.text_to_id(Fixtures.POTION_UID))
	var file_column := _path_column(PROPERTY_HINT_FILE)
	assert_str(file_column.get_cell_path(potion_path)).is_equal(Fixtures.POTION_UID)
	var file_path_column := _path_column(PathColumn.PROPERTY_HINT_FILE_PATH as PropertyHint)
	assert_str(file_path_column.get_cell_path(potion_path)).is_equal(potion_path)


func test_path_tooltip_shows_the_path_and_the_type() -> void:
	var column := _path_column(PROPERTY_HINT_FILE)
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_str(column._get_tooltip(&"row", String(Fixtures.POTION_UID))).is_equal(
		"%s\nType: YardTestItem" % potion.resource_path,
	)
	assert_str(column._get_tooltip(&"row", PathColumn.INVALID_UID)).is_equal(
		'"%s"' % PathColumn.INVALID_UID,
	)


@warning_ignore("unused_parameter")
func test_path_tooltip_does_not_load_the_file(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var path := "res://test/fixtures/registries/dungeons.tres"
	var was_cached := ResourceLoader.has_cached(path)
	var tooltip := _path_column(PROPERTY_HINT_FILE)._get_tooltip(&"row", path)
	assert_str(tooltip).starts_with(path + "\n")
	assert_bool(ResourceLoader.has_cached(path)).is_equal(was_cached)


@warning_ignore("unused_parameter")
func test_closing_the_file_dialog_cancels_the_edit(
	do_skip := not Engine.is_editor_hint(),
	skip_reason := REQUIRES_EDITOR,
) -> void:
	var dialog: EditorFileDialog = _edit(_path_column(PROPERTY_HINT_DIR), "")
	dialog.canceled.emit()
	assert_bool(_table.is_editing()).is_false()
	assert_array(_edits).is_empty()

#endregion
