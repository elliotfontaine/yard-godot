# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## Theme items of the generic spreadsheet: where they come from, and how they are overridden.

const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")

const THEME_OVERRIDE_PROPERTIES: Array[String] = [
	"theme_override_colors/font_color",
	"theme_override_colors/font_readonly_color",
	"theme_override_colors/font_selected_color",
	"theme_override_colors/header_font_color",
	"theme_override_colors/header_font_filtered_color",
	"theme_override_colors/grid_color",
	"theme_override_constants/row_height",
	"theme_override_constants/header_height",
	"theme_override_constants/cell_margin",
	"theme_override_fonts/font",
	"theme_override_fonts/header_font",
	"theme_override_font_sizes/font_size",
	"theme_override_font_sizes/header_font_size",
	"theme_override_icons/sort_arrow",
	"theme_override_icons/filter",
	"theme_override_styles/panel",
	"theme_override_styles/focus",
	"theme_override_styles/header",
	"theme_override_styles/header_hover",
	"theme_override_styles/row",
	"theme_override_styles/row_alternate",
	"theme_override_styles/row_selected",
	"theme_override_styles/row_selected_focus",
	"theme_override_styles/selected_cell",
	"theme_override_styles/active_cell",
	"theme_override_styles/active_cell_unfocused",
	"theme_override_styles/missing_cell",
]

var _table: DataTable


func before_test() -> void:
	_table = auto_free(DataTable.new())
	add_child(_table)


func test_theme_items_fall_back_to_the_tree_items() -> void:
	assert_that(_table.get_font_color()).is_equal(_table.get_theme_color(&"font_color", &"Tree"))
	assert_that(_table.get_font_readonly_color()).is_equal(
		_table.get_theme_color(&"font_disabled_color", &"Tree"),
	)
	assert_that(_table.get_font_selected_color()).is_equal(
		_table.get_theme_color(&"font_selected_color", &"Tree"),
	)
	assert_object(_table.get_font()).is_same(_table.get_theme_font(&"font", &"Tree"))
	assert_int(_table.get_font_size()).is_equal(_table.get_theme_font_size(&"font_size", &"Tree"))


func test_theme_items_come_from_the_data_table_type_of_the_theme() -> void:
	var table := _add_table_with_theme_color(&"font_color", Color.RED)
	assert_that(table.get_font_color()).is_equal(Color.RED)
	# The items the theme doesn't define still fall back to the Tree items.
	assert_that(table.get_font_selected_color()).is_equal(
		table.get_theme_color(&"font_selected_color", &"Tree"),
	)


func test_theme_overrides_come_before_the_theme() -> void:
	var table := _add_table_with_theme_color(&"font_color", Color.RED)
	table.add_theme_color_override(&"font_color", Color.BLUE)
	table.add_theme_font_size_override(&"font_size", 31)
	await get_tree().process_frame
	assert_that(table.get_font_color()).is_equal(Color.BLUE)
	assert_int(table.get_font_size()).is_equal(31)

	table.remove_theme_color_override(&"font_color")
	await get_tree().process_frame
	assert_that(table.get_font_color()).is_equal(Color.RED)


func test_the_filter_icon_has_no_fallback_and_shows_in_the_filter_field() -> void:
	var filter_field: LineEdit = _table._filter_line_edit
	assert_object(filter_field.right_icon).is_null()

	var icon := PlaceholderTexture2D.new()
	_table.add_theme_icon_override(&"filter", icon)
	await get_tree().process_frame
	assert_object(filter_field.right_icon).is_same(icon)


func test_every_theme_item_has_an_override_property() -> void:
	var names: Array[String] = []
	for property: Dictionary in _table.get_property_list():
		if str(property.name).begins_with("theme_override_"):
			names.append(property.name)
	assert_array(names).contains_exactly(THEME_OVERRIDE_PROPERTIES)


func test_theme_overrides_are_saved_with_the_scene() -> void:
	assert_int(_get_property_usage("theme_override_colors/font_color") & PROPERTY_USAGE_STORAGE) \
			.is_zero()

	_table.set(&"theme_override_colors/font_color", Color.BLUE)
	assert_int(_get_property_usage("theme_override_colors/font_color") & PROPERTY_USAGE_STORAGE) \
			.is_not_zero()
	var scene := PackedScene.new()
	scene.pack(_table)
	var copy: DataTable = auto_free(scene.instantiate())
	assert_bool(copy.has_theme_color_override(&"font_color")).is_true()
	assert_that(copy.get_theme_color(&"font_color")).is_equal(Color.BLUE)


## A new table inside a control whose theme sets [param item] of the DataTable type.
func _add_table_with_theme_color(item: StringName, color: Color) -> DataTable:
	var theme := Theme.new()
	theme.set_color(item, &"DataTable", color)
	var themed_parent: Control = auto_free(Control.new())
	themed_parent.theme = theme
	add_child(themed_parent)
	var table := DataTable.new()
	themed_parent.add_child(table)
	return table


func _get_property_usage(property_name: String) -> int:
	for property: Dictionary in _table.get_property_list():
		if property.name == property_name:
			return property.usage
	return 0
