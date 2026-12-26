# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
class_name DataTable
extends Control
## A control used to display and edit rows of data in typed columns.
##
## Each row is a [Dictionary] of values, identified by a unique [StringName]. Each column is a
## [DataTableColumn], a resource that decides how its cells are drawn, edited, sorted and filtered.
## [codeblock]
## var price := DataTableColumn.new(&"price", "Price")
## price.alignment = HORIZONTAL_ALIGNMENT_RIGHT
##
## var table := DataTable.new()
## table.columns = [DataTableColumn.new(&"name", "Name"), price]
## table.set_rows({
##     &"potion": { &"name": "Potion", &"price": 10 },
##     &"sword": { &"name": "Sword", &"price": 30 },
## })
## add_child(table)
## [/codeblock]
## Rows and columns are always referred to by ID, so sorting and filtering never invalidate a
## reference. An empty ID ([code]&""[/code]) means "none".
## [br][br]
## [b]Theme:[/b] Each theme item below is taken from the theme overrides of the table, or else from
## the [code]DataTable[/code] type of its [Theme], or else from the [Tree] item or the value in
## parentheses. So without overrides, the table follows the theme of the UI it is placed in.
## Overrides can be set in the inspector, under Theme Overrides, or with methods such as
## [method Control.add_theme_color_override].
## [br][br]
## [b]Colors:[/b][br]
## - [code]font_color[/code] ([theme_item Tree.font_color]): text of the cells.[br]
## - [code]font_readonly_color[/code] ([theme_item Tree.font_disabled_color]): text of the cells
## that can't be edited because of their column. See [method DataTableColumn.draw_text].[br]
## - [code]font_selected_color[/code] ([theme_item Tree.font_selected_color]): text of the selected
## rows.[br]
## - [code]header_font_color[/code] ([theme_item Tree.title_button_color]): text of the headers.
## Headers of read-only columns use [code]font_readonly_color[/code].[br]
## - [code]header_font_filtered_color[/code] ([code]Color(1, 0.85, 0.3)[/code]): text of the header
## of [member filter_column], while a filter is active.[br]
## - [code]grid_color[/code] ([code]Color(0.7, 0.7, 0.7, 0.25)[/code]): lines between cells. If
## fully transparent, no line is drawn.
## [br][br]
## [b]Constants:[/b][br]
## - [code]row_height[/code] ([code]0[/code]): height of the rows, in pixels. If [code]0[/code],
## twice [code]font_size[/code].[br]
## - [code]header_height[/code] ([code]0[/code]): height of the headers, in pixels. If
## [code]0[/code], twice [code]header_font_size[/code].[br]
## - [code]cell_margin[/code] ([code]5[/code]): horizontal space between the edges of a cell and its
## content, in pixels.
## [br][br]
## [b]Fonts:[/b][br]
## - [code]font[/code] ([theme_item Tree.font]): font of the cells.[br]
## - [code]header_font[/code] ([theme_item Tree.title_button_font]): font of the headers.
## [br][br]
## [b]Font sizes:[/b][br]
## - [code]font_size[/code] ([theme_item Tree.font_size]): font size of the cells.[br]
## - [code]header_font_size[/code] ([theme_item Tree.title_button_font_size]): font size of the
## headers.
## [br][br]
## [b]Icons:[/b][br]
## - [code]sort_arrow[/code] ([theme_item Tree.arrow]): sort button of the headers, pointing down.
## Flipped vertically for the ascending order.[br]
## - [code]filter[/code] (none): drawn at the right of the field that edits the filter of a column.
## [br][br]
## [b]Styles:[/b][br]
## - [code]panel[/code] ([theme_item Tree.panel]): background of the table.[br]
## - [code]focus[/code] ([theme_item Tree.focus]): drawn over the table when it has keyboard
## focus.[br]
## - [code]header[/code] ([theme_item Tree.title_button_normal]): background of the headers.[br]
## - [code]header_hover[/code] ([theme_item Tree.title_button_hover]): background of the hovered
## header.[br]
## - [code]row[/code] (none): background of the rows.[br]
## - [code]row_alternate[/code] ([code]row[/code]): background of every other row.[br]
## - [code]row_selected[/code] ([theme_item Tree.selected]): drawn over the background of the
## selected rows, while the table doesn't have focus.[br]
## - [code]row_selected_focus[/code] ([theme_item Tree.selected_focus]): drawn over the background
## of the selected rows, while the table has focus.[br]
## - [code]active_cell[/code] ([theme_item Tree.cursor]): drawn over the active cell, while the
## table has focus.[br]
## - [code]active_cell_unfocused[/code] ([theme_item Tree.cursor_unfocused]): drawn over the active
## cell, while the table doesn't have focus.[br]
## - [code]missing_cell[/code] (none): background of the cells for which the row has no value.

## Emitted when the active cell changes. Both IDs are empty if there is no active cell anymore.
signal active_cell_changed(row: StringName, column: StringName)
## Emitted when the set of selected rows changes. See [method get_selected_rows].
signal selection_changed
## Emitted when a cell is clicked with any mouse button, once the active cell and the selection
## have been updated. A right click also moves the active cell, and selects its row unless it is
## already selected, so that a context menu can act on the selection. [param at_position] is local
## to the table.
signal cell_clicked(
	row: StringName,
	column: StringName,
	at_position: Vector2,
	mouse_button_index: int,
)
## Emitted when the user double-clicks a cell, or presses [code]ui_accept[/code] while it is active,
## without starting an edit: the cell can't be edited, or its column has no editor.
signal cell_activated(row: StringName, column: StringName)
## Emitted when the user changes the value of a cell, once the edit has ended, so that a handler can
## replace the rows and the columns. Not emitted by [method set_cell_value].
signal cell_edited(row: StringName, column: StringName, old_value: Variant, new_value: Variant)
## Emitted when a column header is clicked with any mouse button. [param at_position] is local to
## the table.
signal header_clicked(column: StringName, at_position: Vector2, mouse_button_index: int)
## Emitted when a click is issued within the rect of the table but on empty space, neither on a cell nor a header.
signal empty_clicked(at_position: Vector2, mouse_button_index: int)
## Emitted when the user resizes a column.
signal column_resized(column: StringName, new_width: float)
## Emitted when the displayed rows or their order change. See [method get_displayed_rows].
signal displayed_rows_changed

enum SelectMode {
	SELECT_NONE, ## Rows can't be selected. The active cell can still be moved.
	SELECT_SINGLE, ## Only one row can be selected at a time.
	SELECT_MULTI, ## Several rows can be selected, by holding [kbd]Shift[/kbd] or [kbd]Ctrl[/kbd].
}

## The columns of the table, in order. Frozen columns are displayed first.
## [br][br]
## [b]Note:[/b] Modifying the returned array in place has no effect on the table. Assign a new
## array, or use [method add_column] and [method remove_column].
## [br][br]
## [b]Note:[/b] A column can only be in one table at a time. Columns that are in another table are
## left out, with an error.
@export var columns: Array[DataTableColumn] = []
## If [code]false[/code], no cell can be edited by the user. Unlike
## [member DataTableColumn.read_only], it doesn't change the color of the text.
@export var editable: bool = true
## Whether the user can select no row, one row, or several.
@export var select_mode: SelectMode = SelectMode.SELECT_MULTI
## If [code]true[/code], column headers are visible.
@export var header_visible: bool = true
## If [code]true[/code], the user can resize columns by dragging the edge of their header.
@export var column_resizing_enabled: bool = true

@export_group("Sort and Filter")
## If [code]true[/code], the user can sort rows from the column headers.
@export var sorting_enabled: bool = true
## If [code]true[/code], the user can filter rows by double-clicking a column header.
@export var filtering_enabled: bool = true
## ID of the column that sorts the rows. If empty, rows keep the order they were added in.
@export var sort_column: StringName = &""
## If [code]true[/code], rows are sorted in ascending order.
@export var sort_ascending: bool = true
## ID of the column that [member filter_text] is searched in. If empty, all rows are displayed. The
## filter is cleared when its column is removed.
@export var filter_column: StringName = &""
## Only the rows whose cell in [member filter_column] contains this text are displayed. The case is
## ignored.
@export var filter_text: String = ""

@export_group("Scroll", "scroll_")
## Vertical scroll position, in rows. Can be fractional.
## [br][br]
## [b]Note:[/b] Can be set before the table is laid out. It is then applied with the first layout.
@export var scroll_vertical: float = 0.0
## Horizontal scroll position, in pixels. Frozen columns don't scroll.
@export var scroll_horizontal: int = 0
## If [code]true[/code], the minimum height of the table fits all its displayed rows, instead of
## scrolling vertically.
@export var scroll_fit_content_height: bool = false
## If [code]true[/code], the minimum width of the table fits all its columns, instead of scrolling
## horizontally.
@export var scroll_fit_content_width: bool = false

# Theme items resolved for the columns. See the class description.

## Text [Color] of the cells. Read-only: to change it, override the [code]font_color[/code] theme
## item.
var font_color: Color:
	get:
		return Color()
## Text [Color] of the cells that can't be edited because of their column. Read-only: to change it,
## override the [code]font_readonly_color[/code] theme item.
var font_readonly_color: Color:
	get:
		return Color()
## Text [Color] of the selected rows. Read-only: to change it, override the
## [code]font_selected_color[/code] theme item.
var font_selected_color: Color:
	get:
		return Color()
## [Font] of the cells. Read-only: to change it, override the [code]font[/code] theme item.
var font: Font:
	get:
		return null
## Font size of the cells. Read-only: to change it, override the [code]font_size[/code] theme item.
var font_size: int:
	get:
		return 0
## Horizontal space between the edges of a cell and its content, in pixels. Read-only: to change
## it, override the [code]cell_margin[/code] theme item.
var cell_margin: int:
	get:
		return 0


#region Columns

## Inserts [param column] at [param index] in [member columns]. If [param index] is negative, adds
## it at the end. Fails if a column with the same [member DataTableColumn.id] exists, or if
## [param column] is in another table.
func add_column(column: DataTableColumn, index: int = -1) -> void:
	pass


## Removes a column. Row values for that column are kept.
func remove_column(column: StringName) -> void:
	pass


## Returns the column with the given ID, or [code]null[/code] if there is none.
func get_column(column: StringName) -> DataTableColumn:
	return null


## Returns the IDs of the visible columns in display order, frozen columns first.
func get_displayed_columns() -> Array[StringName]:
	return []


## Returns the width at which a column is displayed, in pixels. It can differ from
## [member DataTableColumn.width] if the column is fitted or expanded.
func get_column_width(column: StringName) -> float:
	return 0.0

#endregion


#region Rows

## Replaces all rows. [param rows] maps each row ID ([StringName]) to a [Dictionary] of cell values
## by column ID ([StringName]). Sorting and filtering are applied to the new rows. The active cell,
## the selection and the scroll position are kept as long as their rows are still displayed.
## [br][br]
## [b]Note:[/b] The table works on a shallow copy of each row, so editing a cell doesn't change
## [param rows]. Use [signal cell_edited] to update your data. Values such as [Array],
## [Dictionary] and [Resource] are still shared with [param rows].
func set_rows(rows: Dictionary) -> void:
	pass


## Sets the cell values of a row, by column ID ([StringName]). If the row doesn't exist, it is
## added, placed according to the current sorting and filtering. Otherwise, all its values are
## replaced, and the row stays in place until [method update_displayed_rows] is called. See also
## [method set_cell_value].
func set_row(row: StringName, cells: Dictionary) -> void:
	pass


## Removes a row. If it was active or selected, it no longer is.
func remove_row(row: StringName) -> void:
	pass


## Removes all rows. Columns are kept.
func clear_rows() -> void:
	pass


## Returns [code]true[/code] if the row exists, even if it is filtered out.
func has_row(row: StringName) -> bool:
	return false


## Returns a copy of the cell values of a row, by column ID.
func get_row(row: StringName) -> Dictionary:
	return { }


## Returns the IDs of all rows, in the order they were added.
func get_rows() -> Array[StringName]:
	return []


## Returns the IDs of the rows left by the filter, in sorted order. This includes the rows that are
## scrolled out of view.
func get_displayed_rows() -> Array[StringName]:
	return []


## Sorts and filters the rows again. Rows don't move when their values change, to stay in place
## while the user edits them. Call this method to update their position.
func update_displayed_rows() -> void:
	pass

#endregion


#region Cells

## Returns [code]true[/code] if the row has a value for that column, even [code]null[/code].
func has_cell(row: StringName, column: StringName) -> bool:
	return false


## Returns the value of a cell, or [code]null[/code] if it doesn't exist.
func get_cell_value(row: StringName, column: StringName) -> Variant:
	return null


## Sets the value of a cell. Does not emit [signal cell_edited].
func set_cell_value(row: StringName, column: StringName, value: Variant) -> void:
	pass


## Starts editing a cell, as if the user double-clicked it, but without emitting
## [signal cell_activated]. Returns [code]false[/code] if the cell can't be edited or its column has
## no editor. See [method DataTableColumn.is_cell_editable].
func edit_cell(row: StringName, column: StringName) -> bool:
	return false


## Returns [code]true[/code] if a cell is being edited.
func is_editing() -> bool:
	return false


## Ends the current edit and restores the value of the cell. This also happens when the row or the
## column being edited is removed.
func cancel_edit() -> void:
	pass

#endregion


#region Active cell and selection

## Moves the active cell, selects its row and scrolls to it. The active cell is the one that
## receives keyboard input. If either ID is empty, clears the active cell and the selection.
func set_active_cell(row: StringName, column: StringName) -> void:
	pass


## Returns the row ID of the active cell.
func get_active_row() -> StringName:
	return &""


## Returns the column ID of the active cell.
func get_active_column() -> StringName:
	return &""


## Selects the given rows only. [param rows] is an [Array] of row IDs ([StringName]). The active cell
## doesn't move. Rows that aren't displayed are left out. With [constant SELECT_SINGLE], only the
## first row is selected, and with [constant SELECT_NONE], none.
func set_selected_rows(rows: Array) -> void:
	pass


## Returns the IDs of the selected rows, in display order.
func get_selected_rows() -> Array[StringName]:
	return []


## Returns [code]true[/code] if the row is selected.
func is_row_selected(row: StringName) -> bool:
	return false


## Selects all displayed rows. Requires [constant SELECT_MULTI]. If there is no active cell, the
## first cell of the first displayed row becomes active.
func select_all() -> void:
	pass


## Deselects all rows. The active cell doesn't move.
func deselect_all() -> void:
	pass

#endregion


#region Layout

## Returns the ID of the row at [param at_position], in local coordinates.
func get_row_at_position(at_position: Vector2) -> StringName:
	return &""


## Returns the ID of the column at [param at_position], in local coordinates. Headers count as part
## of their column.
func get_column_at_position(at_position: Vector2) -> StringName:
	return &""


## Returns the [Rect2] of a cell in local coordinates, or an empty one if it is out of view.
func get_cell_rect(row: StringName, column: StringName) -> Rect2:
	return Rect2()


## Returns the [Rect2] of a header in local coordinates, or an empty one if it is out of view.
func get_header_rect(column: StringName) -> Rect2:
	return Rect2()


## Scrolls by the smallest amount that brings a cell into view.
func ensure_cell_visible(row: StringName, column: StringName) -> void:
	pass


## Returns the horizontal scroll bar.
## [br][br]
## [b]Warning:[/b] This is a required internal node, removing and freeing it may cause a crash. If
## you wish to hide it, use its [member CanvasItem.visible] property.
func get_h_scroll_bar() -> HScrollBar:
	return null


## Returns the vertical scroll bar.
## [br][br]
## [b]Warning:[/b] This is a required internal node, removing and freeing it may cause a crash. If
## you wish to hide it, use its [member CanvasItem.visible] property.
func get_v_scroll_bar() -> VScrollBar:
	return null

#endregion
