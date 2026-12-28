# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The shipped texture column: how it draws textures, and their text.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_column.gd"
)
const DataTableTextureColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_texture_column.gd"
)

var _table: DataTable
var _column: RecordedTextureColumn
var _texture := ImageTexture.create_from_image(Image.create(16, 8, false, Image.FORMAT_RGBA8))


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_table.size = Vector2(800.0, 400.0)
	_column = RecordedTextureColumn.new(&"icon", "Icon")
	var columns: Array[DataTableColumn] = [_column]
	_table.columns = columns


func _redraw() -> void:
	_table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame


func test_textures_are_drawn_with_the_alignment_and_filter_of_the_column() -> void:
	_column.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_column.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table.set_rows({ &"sword": { &"icon": _texture }, &"text": { &"icon": "not a texture" } })
	await _redraw()
	assert_array(_column.drawn_icons) \
			.is_equal([[_texture, HORIZONTAL_ALIGNMENT_RIGHT, CanvasItem.TEXTURE_FILTER_NEAREST]])


func test_the_text_of_a_texture_is_its_name_or_its_file_name() -> void:
	var named := PlaceholderTexture2D.new()
	named.resource_name = "Sword"
	assert_str(_column._get_text(named)).is_equal("Sword")
	var saved := PlaceholderTexture2D.new()
	saved.resource_path = "res://textures/sword.png"
	assert_str(_column._get_text(saved)).is_equal("sword.png")
	assert_str(_column._get_text("not a texture")).is_empty()
	assert_that(_column._get_sort_key(named)).is_equal("Sword")
	assert_str(_column._get_tooltip(&"sword", named)).is_equal("Sword")


func test_cells_have_no_editor() -> void:
	_table.set_rows({ &"sword": { &"icon": _texture } })
	var activated: Array = []
	_table.cell_activated.connect(
		func(row: StringName, column: StringName) -> void:
			activated.append([row, column])
	)
	assert_bool(_table.edit_cell(&"sword", &"icon")).is_false()
	_table.grab_focus()
	_table.set_active_cell(&"sword", &"icon")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	_table._gui_input(enter)
	assert_array(activated).is_equal([[&"sword", &"icon"]])


func test_setting_the_texture_filter_emits_changed() -> void:
	var emitted := { "count": 0 }
	_column.changed.connect(func() -> void: emitted.count += 1)
	_column.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	assert_int(emitted.count).is_equal(1)


## Records the textures it draws, with their alignment and filter.
class RecordedTextureColumn extends DataTableTextureColumn:
	var drawn_icons: Array = []


	func draw_icon(
		rect: Rect2,
		texture: Texture2D,
		icon_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
		modulate: Color = Color.WHITE,
		filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_PARENT_NODE,
	) -> Rect2:
		drawn_icons.append([texture, icon_alignment, filter])
		return super(rect, texture, icon_alignment, modulate, filter)
