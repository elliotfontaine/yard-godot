# SPDX-FileCopyrightText: 2025, Giuseppe Pica (jospic) <https://github.com/jospic/dynamicdatatable>
# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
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
## [b]Selection:[/b] The [i]selected cells[/i] are those of the selected rows, in the selected
## columns. The user selects them by dragging the mouse, or with the click and the arrow keys while
## holding [kbd]Shift[/kbd]: the active cell stays where the selection starts. A click while holding
## [kbd]Ctrl[/kbd] only adds or removes a row. See [method get_selected_rows] and
## [method get_selected_columns].
## [br][br]
## [b]Editing:[/b] The user edits the selected cells together: the value given to the active cell
## goes in all those whose column can hold it. If the active cell isn't one of them, it is edited
## alone. See [signal cells_edited] and [method DataTableColumn._can_hold].
## [br][br]
## [b]Clipboard:[/b] The selected cells are copied as text, in the format of the spreadsheets, and
## pasted as far as their column accepts it. See [method copy] and [method paste].
## [br][br]
## [b]Theme:[/b] Each theme item below is taken from the theme overrides of the table, or else from
## the [code]DataTable[/code] type of its [Theme], or else from the default value in parentheses
## (hardcoded or coming from [Tree]). So without overrides, the table follows the theme of the UI
## it is placed in.
## Overrides can be set in the inspector, under Theme Overrides, or with methods such as
## [method Control.add_theme_color_override]. Columns can get the items they draw cells with from
## methods such as [method get_font_color].
## [br][br]
## [b]Colors:[/b][br]
## - [code]font_color[/code] ([theme_item Tree.font_color]): text of the cells.[br]
## - [code]font_readonly_color[/code] ([theme_item Tree.font_disabled_color]): text of the cells that can't be edited because of their column. See [method DataTableColumn.draw_text].[br]
## - [code]font_selected_color[/code] ([theme_item Tree.font_selected_color]): text of the cells selected with the active one.[br]
## - [code]header_font_color[/code] ([theme_item Tree.title_button_color]): text of the headers. Headers of read-only columns use [code]font_readonly_color[/code].[br]
## - [code]header_font_filtered_color[/code] ([code]Color(1, 0.85, 0.3)[/code]): text of the header of [member filter_column], while a filter is active.[br]
## - [code]grid_color[/code] ([code]Color(0.7, 0.7, 0.7, 0.25)[/code]): lines between cells. If fully transparent, no line is drawn.[br]
## - [code]selection_line_color[/code] ([code]Color(0.44, 0.73, 0.98)[/code]): lines at the left of the selected rows, and under the headers of the selected columns. If fully transparent, no line is drawn.
## [br][br]
## [b]Constants:[/b][br]
## - [code]row_height[/code] ([code]0[/code]): height of the rows, in pixels. If [code]0[/code], twice [code]font_size[/code].[br]
## - [code]header_height[/code] ([code]0[/code]): height of the headers, in pixels. If [code]0[/code], twice [code]header_font_size[/code].[br]
## - [code]cell_margin[/code] ([code]5[/code]): horizontal space between the edges of a cell and its content, in pixels.
## [br][br]
## [b]Fonts:[/b][br]
## - [code]font[/code] ([theme_item Tree.font]): font of the cells.[br]
## - [code]header_font[/code] ([theme_item Tree.title_button_font]): font of the headers.
## [br][br]
## [b]Font sizes:[/b][br]
## - [code]font_size[/code] ([theme_item Tree.font_size]): font size of the cells.[br]
## - [code]header_font_size[/code] ([theme_item Tree.title_button_font_size]): font size of the headers.
## [br][br]
## [b]Icons:[/b][br]
## - [code]sort_arrow[/code] ([theme_item Tree.arrow]): sort button of the headers, pointing down. Flipped vertically for the ascending order.[br]
## - [code]filter[/code] (none): drawn at the right of the field that edits the filter of a column.
## [br][br]
## [b]Styles:[/b][br]
## - [code]panel[/code] ([theme_item Tree.panel]): background of the table.[br]
## - [code]focus[/code] ([theme_item Tree.focus]): drawn over the table when it has keyboard focus.[br]
## - [code]header[/code] ([theme_item Tree.title_button_normal]): background of the headers.[br]
## - [code]header_hover[/code] ([theme_item Tree.title_button_hover]): background of the hovered header.[br]
## - [code]row[/code] (none): background of the rows.[br]
## - [code]row_alternate[/code] ([code]row[/code]): background of every other row.[br]
## - [code]selected_cell[/code] ([theme_item Tree.selected]): drawn over the cells selected with the active one. It should be translucent.[br]
## - [code]active_cell[/code] ([theme_item Tree.cursor]): drawn around the active cell and the cells selected with it, while the table has focus.[br]
## - [code]active_cell_unfocused[/code] ([theme_item Tree.cursor_unfocused]): drawn around the active cell and the cells selected with it, while the table doesn't have focus.[br]
## - [code]missing_cell[/code] (none): background of the cells for which the row has no value.

## Emitted when the active cell changes. Both IDs are empty if there is no active cell anymore.
signal active_cell_changed(row: StringName, column: StringName)
## Emitted when the selected rows or columns change. See [method get_selected_rows] and
## [method get_selected_columns].
signal selection_changed
## Emitted when a cell is clicked with any mouse button, once the active cell and the selection
## have been updated. A click that extends the selection doesn't move the active cell. A right click
## moves it, and selects its row and its column unless they already are, so that a context menu can
## act on the selection. [param at_position] is local to the table.
signal cell_clicked(
	row: StringName,
	column: StringName,
	at_position: Vector2,
	mouse_button_index: int,
)
## Emitted when the user double-clicks a cell, or presses [code]ui_accept[/code] while it is active,
## without starting an edit: the cell can't be edited, or its column has no editor.
signal cell_activated(row: StringName, column: StringName)
## Emitted once for all the cells that the user changes together, by editing, resetting or pasting
## them. The edit has then ended, so that a handler can replace the rows and the columns. Not emitted
## by [method set_cell_value].
## [br][br]
## [param edits] has a [Dictionary] for each cell whose value changes:[br]
## - [code]row[/code] and [code]column[/code]: IDs of the cell.[br]
## - [code]old_value[/code]: its previous value.[br]
## - [code]new_value[/code]: its new value, which the table already shows. Missing if the cell goes
## back to its default value: the table doesn't know it, and shows the previous one until
## [method set_cell_value] is called.
## [br][br]
## [param refused] has one for each cell that can't be edited, or can't have its new value, with the
## same keys. See [method DataTableColumn.is_cell_editable], [method DataTableColumn.commit_edit]
## and [method paste]. The [code]row[/code] or the [code]column[/code] is empty for what is pasted
## past the end of the table.
signal cells_edited(edits: Array[Dictionary], refused: Array[Dictionary])
## Emitted when a column header is clicked with any mouse button. [param at_position] is local to
## the table.
signal header_clicked(column: StringName, at_position: Vector2, mouse_button_index: int)
## Emitted when a click is issued within the rect of the table but on empty space, neither on a
## cell nor a header.
signal empty_clicked(at_position: Vector2, mouse_button_index: int)
## Emitted when the user resizes a column.
signal column_resized(column: StringName, new_width: float)
## Emitted when the displayed rows or their order change. See [method get_displayed_rows].
signal displayed_rows_changed

enum SelectMode {
	SELECT_NONE, ## Rows can't be selected. The active cell can still be moved.
	SELECT_SINGLE, ## Only one row can be selected at a time.
	SELECT_MULTI, ## Several rows and columns can be selected.
}

const DataTableColumn := preload("./data_table_column.gd")

# Theme items, with the Tree item or the value each one falls back to. See _update_theme_cache().
const _THEME_TYPE := &"DataTable"
const _THEME_COLORS: Dictionary[StringName, Variant] = {
	&"font_color": &"font_color",
	&"font_readonly_color": &"font_disabled_color",
	&"font_selected_color": &"font_selected_color",
	&"header_font_color": &"title_button_color",
	&"header_font_filtered_color": Color(1.0, 0.85, 0.3),
	&"grid_color": Color(0.7, 0.7, 0.7, 0.25),
	&"selection_line_color": Color(0.44, 0.73, 0.98),
}
const _THEME_CONSTANTS: Dictionary[StringName, int] = {
	&"row_height": 0,
	&"header_height": 0,
	&"cell_margin": 5,
}
const _THEME_FONTS: Dictionary[StringName, StringName] = {
	&"font": &"font",
	&"header_font": &"title_button_font",
}
const _THEME_FONT_SIZES: Dictionary[StringName, StringName] = {
	&"font_size": &"font_size",
	&"header_font_size": &"title_button_font_size",
}
const _THEME_ICONS: Dictionary[StringName, StringName] = {
	&"sort_arrow": &"arrow",
	&"filter": &"",
}
const _THEME_STYLES: Dictionary[StringName, StringName] = {
	&"panel": &"panel",
	&"focus": &"focus",
	&"header": &"title_button_normal",
	&"header_hover": &"title_button_hover",
	&"row": &"",
	&"row_alternate": &"",
	&"selected_cell": &"selected",
	&"active_cell": &"cursor",
	&"active_cell_unfocused": &"cursor_unfocused",
	&"missing_cell": &"",
}

const _DRAWING_ERROR := "A column can only draw while the table draws its cells."
const _SELECTION_LINE_WIDTH := 3.0
const _MAX_SHAPED_TEXTS := 200 # Per column. Should be more than the texts in view.
# A field of tab-separated text, quoted or not, and what ends it.
const _TSV_FIELD := "(?:\"((?:[^\"]++|\"\")*+)\"|([^\\t\\n]*))(\\t|\\n|\\z)"
const _SORT_KEY_RANKS: Dictionary[int, int] = {
	TYPE_NIL: 0,
	TYPE_INT: 1,
	TYPE_FLOAT: 1,
	TYPE_STRING: 2,
	TYPE_ARRAY: 3,
}

# From Godot 4.6, trims the text even where no character fits. Godot 4.5 has it too, but adds an
# ellipsis to every text.
static var _text_overrun_behavior := (
	ClassDB.class_get_integer_constant(&"TextServer", &"OVERRUN_TRIM_ELLIPSIS_FORCE")
	if Engine.get_version_info().hex >= 0x040600
	else int(TextServer.OVERRUN_TRIM_ELLIPSIS)
) as TextServer.OverrunBehavior
# Stands in for the clipboard of the system where there is none, as in headless mode.
static var _local_clipboard := ""

## The columns of the table, in order. Frozen columns are displayed first.
## [br][br]
## [b]Note:[/b] Modifying the returned array in place has no effect on the table. Assign a new
## array, or use [method add_column] and [method remove_column].
## [br][br]
## [b]Note:[/b] A column can only be in one table at a time. Columns that are in another table are
## left out, with an error.
@export var columns: Array[DataTableColumn] = []:
	get:
		return _all_columns.duplicate()
	set(value):
		_set_columns(value)
## If [code]false[/code], no cell can be edited by the user. Unlike
## [member DataTableColumn.read_only], it doesn't change the color of the text.
@export var editable: bool = true
## Whether the user can select no row, one row, or several.
@export var select_mode: SelectMode = SelectMode.SELECT_MULTI
## If [code]true[/code], the table handles the [code]ui_copy[/code], [code]ui_cut[/code] and
## [code]ui_paste[/code] shortcuts.
@export var shortcut_keys_enabled: bool = true
## If [code]true[/code], column headers are visible.
@export var header_visible: bool = true:
	set(value):
		header_visible = value
		_update_header_height()
## If [code]true[/code], the user can resize columns by dragging the edge of their header.
@export var column_resizing_enabled: bool = true

@export_group("Sort and Filter")
## If [code]true[/code], the user can sort rows from the column headers.
@export var sorting_enabled: bool = true:
	set(value):
		sorting_enabled = value
		queue_redraw()
## If [code]true[/code], the user can filter rows by double-clicking a column header.
@export var filtering_enabled: bool = true
## ID of the column that sorts the rows, with the keys of [method DataTableColumn._get_sort_key].
@export var sort_column: StringName = &"":
	set(value):
		if value != sort_column:
			sort_column = value
			_is_sorted_order_outdated = true
			_update_navigation()
## If [code]true[/code], rows are sorted in ascending order.
@export var sort_ascending: bool = true:
	set(value):
		if value != sort_ascending:
			sort_ascending = value
			_is_sorted_order_outdated = true
			_update_navigation()
## ID of the column that [member filter_text] is searched in. If empty, all rows are displayed. The
## filter is cleared when its column is removed.
@export var filter_column: StringName = &"":
	set(value):
		if value != filter_column:
			filter_column = value
			_update_navigation()
## Only the rows whose cell in [member filter_column] contains this text are displayed. The case is
## ignored.
@export var filter_text: String = "":
	set(value):
		if value != filter_text:
			filter_text = value
			_update_navigation()

@export_group("Scroll", "scroll_")
## Vertical scroll position, in rows. Can be fractional.
## [br][br]
## [b]Note:[/b] Can be set before the table is laid out. It is then applied with the first layout.
@export var scroll_vertical: float = 0.0:
	get:
		if _is_scroll_pending or not _scroll_container or _row_height <= 0:
			return _requested_scroll.x
		return _scroll_container.scroll_vertical / _row_height
	set(value):
		_requested_scroll = Vector2(value, scroll_horizontal)
		_apply_scroll()
## Horizontal scroll position, in pixels. Frozen columns don't scroll.
@export var scroll_horizontal: int = 0:
	get:
		if _is_scroll_pending or not _scroll_container:
			return int(_requested_scroll.y)
		return _scroll_container.scroll_horizontal
	set(value):
		_requested_scroll = Vector2(scroll_vertical, value)
		_apply_scroll()
## If [code]true[/code], the minimum height of the table fits all its displayed rows, instead of
## scrolling vertically.
@export var scroll_fit_content_height: bool = false:
	set(value):
		scroll_fit_content_height = value
		_update_content_size()
## If [code]true[/code], the minimum width of the table fits all its columns, instead of scrolling
## horizontally.
@export var scroll_fit_content_width: bool = false:
	set(value):
		scroll_fit_content_width = value
		_update_content_size()
@export_group("")

# Show a red overlay on cells, with opacity based on their drawing performance impact.
var _DEBUG_show_cell_draw_profiling: bool = false

# Row model: key -> cells (the data, in the order rows were added)
var _rows: Dictionary[StringName, Dictionary] = { }
# All rows, sorted. Always outdated while no column sorts the rows.
var _sorted_order: Array[StringName] = []
var _is_sorted_order_outdated := true
# Current visible filtered / sorted order
var _order: Array[StringName] = []

# Active cell and selection. Shift and the drags extend the selection from the active cell. The
# selected columns are in display order.
var _active_row: StringName = &""
var _active_column: StringName = &""
var _selected_rows: Dictionary[StringName, bool] = { }
var _selected_columns: Array[StringName] = []
var _is_dragging_selection := false
var _drag_position := Vector2.ZERO
var _drag_scroll_timer: Timer

# What the last signals reported. See _emit_state_signals().
var _signaled_active_row: StringName = &""
var _signaled_active_column: StringName = &""
var _is_selection_changed := false
var _is_order_changed := false

# Columns: all of them, and the visible ones in display order, with the widths they are drawn at.
var _all_columns: Array[DataTableColumn] = []
var _column_by_id: Dictionary[StringName, DataTableColumn] = { }
var _columns: Array[DataTableColumn] = []
var _column_widths := PackedFloat32Array()
var _laid_out_width := 0.0 # The visible width that the columns expand to fill.
var _column_index_by_id: Dictionary[StringName, int] = { } # Position cache into _columns.
var _frozen_column_count := 0

# Scrolling. A scroll position set before the layout is applied again once the container is sorted.
var _scroll_container: ScrollContainer
var _scroll_content: Control
var _scroll_panel_style: StyleBoxEmpty # Left margin = frozen width
var _requested_scroll := Vector2.ZERO # In rows, then in pixels.
var _is_scroll_pending := false

# Column resizing (dragging a header divider)
var _resizing_column: StringName = &""
var _resizing_start_pos := 0
var _resizing_start_width := 0
var _divider_width := 5

# Header sort rendering
var _sort_icon: Texture2D
var _filter_icon: Texture2D

# Hover state of the header. Only the header shows it, so it is redrawn when it changes, not at each
# mouse motion.
var _mouse_over_divider := -1:
	set(value):
		if value != _mouse_over_divider:
			_mouse_over_divider = value
			_header_canvas.queue_redraw()
var _hovered_header_col: StringName = &"":
	set(value):
		if value != _hovered_header_col:
			_hovered_header_col = value
			_header_canvas.queue_redraw()
var _is_sort_icon_hovered := false:
	set(value):
		if value != _is_sort_icon_hovered:
			_is_sort_icon_hovered = value
			_header_canvas.queue_redraw()

# Column filter (double-click a header to search within that column). While several sort and
# filter properties change at once, the rows are sorted and filtered once, at the end.
var _filter_line_edit: LineEdit
var _filter_edited_column: StringName = &""
var _is_navigation_batched := false

# Editing: the cell being edited, by the editor of its column or by input on the cell, and the
# value previewed in it. A press that the column handles captures the mouse until its release.
var _edited_row: StringName = &""
var _edited_column: StringName = &""
var _editor: Node
var _is_capturing_mouse := false
var _edit_preview: Variant
var _is_edit_previewed := false

# Clipboard: the cells copied last, by row, and their text. Each cell has its text, and its value
# unless the cell is missing. They are pasted as long as the clipboard still holds the text.
var _copied_rows: Array[Array] = []
var _copied_text := ""

# Click detection (single vs. double click)
var _double_click_timer: Timer
var _click_count := 0
var _last_click_pos := Vector2.ZERO
var _double_click_threshold := 400 # milliseconds
var _click_position_threshold := 5 # pixels

# Tooltip tracking
var _tooltip_row: StringName = &""
var _tooltip_col: StringName = &""

# Rendering: the cell being drawn, and from back to front, the canvases that draw the backgrounds of
# the rows, the headers with the lines between columns, the cells of each displayed column, and what
# goes over them. Scrolling moves the strips that the canvases hold: see VerticalStrip.
var _drawn_column: DataTableColumn
var _drawn_column_idx := -1
var _drawn_row: StringName = &""
var _drawn_cell_rect := Rect2()
var _drawn_canvas: Node2D
var _is_drawn_cell_selected := false
var _background_canvas := Node2D.new()
var _background_strip := VerticalStrip.new(_draw_row_background)
var _header_canvas := Node2D.new()
var _cells_layer := Node2D.new()
var _cell_canvases: Array[Node2D] = []
var _cell_strips: Array[VerticalStrip] = []
var _overlay := Node2D.new()

# Texts shaped for each column, by text and font, until the theme changes.
var _shaped_texts: Array[Dictionary] = []

# Theme items resolved by _update_theme_cache().
var _font_color := Color.WHITE
var _font_readonly_color := Color.GRAY
var _font_selected_color := Color.WHITE
var _header_font_color := Color.WHITE
var _header_font_filtered_color := Color.WHITE
var _grid_color := Color.TRANSPARENT
var _selection_line_color := Color.TRANSPARENT
var _row_height := 0.0
var _header_height := 0.0
var _cell_margin := 0
var _font: Font = ThemeDB.fallback_font
var _header_font: Font = ThemeDB.fallback_font
var _font_size := ThemeDB.fallback_font_size
var _header_font_size := ThemeDB.fallback_font_size
var _panel_style: StyleBox
var _focus_style: StyleBox
var _header_style: StyleBox
var _header_hover_style: StyleBox
var _row_style: StyleBox
var _row_alternate_style: StyleBox
var _selected_cell_style: StyleBox
var _active_cell_style: StyleBox
var _active_cell_unfocused_style: StyleBox
var _missing_cell_style: StyleBox

# What _get_text_baseline_y() measures, by font and font size, until the theme changes.
var _baseline_offsets: Dictionary[Array, float] = { }


func _init() -> void:
	_background_canvas.add_child(_background_strip)
	add_child(_background_canvas, false, INTERNAL_MODE_FRONT)
	add_child(_header_canvas, false, INTERNAL_MODE_FRONT)
	add_child(_cells_layer, false, INTERNAL_MODE_FRONT)
	add_child(_overlay, false, INTERNAL_MODE_FRONT)
	_background_canvas.draw.connect(_draw_backgrounds)
	_header_canvas.draw.connect(_draw_header)
	_overlay.draw.connect(_draw_overlay)


func _ready() -> void:
	_update_theme_cache()

	self.focus_mode = Control.FOCUS_ALL
	self.clip_contents = true

	_setup_components()
	_update_column_widths()
	_apply_scroll()

	resized.connect(_on_resized)

	self.anchor_left = 0.0
	self.anchor_top = 0.0
	self.anchor_right = 1.0
	self.anchor_bottom = 1.0

	queue_redraw()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_THEME_CHANGED:
			_update_theme_cache()
			_update_column_caches()
		NOTIFICATION_TRANSLATION_CHANGED:
			_update_column_caches()
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			queue_redraw()
		NOTIFICATION_MOUSE_EXIT:
			_hovered_header_col = &""
			_is_sort_icon_hovered = false
			if _resizing_column == &"":
				_mouse_over_divider = -1


func _get_property_list() -> Array[Dictionary]:
	var properties: Array[Dictionary] = [
		{
			name = "Theme Overrides",
			type = TYPE_NIL,
			hint_string = "theme_override_",
			usage = PROPERTY_USAGE_GROUP,
		},
	]
	for item: StringName in _THEME_COLORS:
		properties.append(
			_get_theme_property(&"colors", item, TYPE_COLOR, "", has_theme_color_override(item)),
		)
	for item: StringName in _THEME_CONSTANTS:
		properties.append(
			_get_theme_property(
				&"constants",
				item,
				TYPE_INT,
				"-16384,16384",
				has_theme_constant_override(item),
			),
		)
	for item: StringName in _THEME_FONTS:
		properties.append(
			_get_theme_property(&"fonts", item, TYPE_OBJECT, "Font", has_theme_font_override(item)),
		)
	for item: StringName in _THEME_FONT_SIZES:
		properties.append(
			_get_theme_property(
				&"font_sizes",
				item,
				TYPE_INT,
				"1,256,1,or_greater,suffix:px",
				has_theme_font_size_override(item),
			),
		)
	for item: StringName in _THEME_ICONS:
		properties.append(
			_get_theme_property(
				&"icons",
				item,
				TYPE_OBJECT,
				"Texture2D",
				has_theme_icon_override(item),
			),
		)
	for item: StringName in _THEME_STYLES:
		properties.append(
			_get_theme_property(
				&"styles",
				item,
				TYPE_OBJECT,
				"StyleBox",
				has_theme_stylebox_override(item),
			),
		)
	return properties


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_mouse_motion(event)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventKey and event.is_pressed() and has_focus():
		_handle_key_input(event as InputEventKey)
	_emit_state_signals()


func _draw() -> void:
	_background_strip.invalidate()
	for strip in _cell_strips:
		strip.invalidate()
	_queue_scroll_redraw()
	if _panel_style:
		draw_style_box(_panel_style, Rect2(Vector2.ZERO, size))


#region PUBLIC METHODS

## Inserts [param column] at [param index] in [member columns]. If [param index] is negative, adds
## it at the end. Fails if a column with the same [member DataTableColumn.id] exists, or if
## [param column] is in another table.
func add_column(column: DataTableColumn, index: int = -1) -> void:
	if _bind_column(column, index):
		_update_columns()
	_emit_state_signals()


## Removes a column. Row values for that column are kept.
func remove_column(column: StringName) -> void:
	var removed_column := get_column(column)
	if not removed_column:
		return
	_unbind_column(removed_column)
	_all_columns.erase(removed_column)
	_column_by_id.erase(column)
	_update_columns()
	if column == filter_column:
		_set_navigation(sort_column, sort_ascending, &"", "")
	_emit_state_signals()


## Returns the column with the given ID, or [code]null[/code] if there is none.
func get_column(column: StringName) -> DataTableColumn:
	return _column_by_id.get(column)


## Returns the IDs of the visible columns in display order, frozen columns first.
func get_displayed_columns() -> Array[StringName]:
	var displayed_columns: Array[StringName] = []
	for column in _columns:
		displayed_columns.append(column.id)
	return displayed_columns


## Returns the width at which a column is displayed, in pixels. It can differ from
## [member DataTableColumn.width] if the column is fitted or expanded.
func get_column_width(column: StringName) -> float:
	var col_idx := _get_column_index(column)
	return _column_widths[col_idx] if col_idx >= 0 else 0.0


## Replaces all rows. [param rows] maps each row ID ([StringName]) to a [Dictionary] of cell values
## by column ID ([StringName]). Sorting and filtering are applied to the new rows. The active cell,
## the selection and the scroll position are kept as long as their rows are still displayed.
## [br][br]
## [b]Note:[/b] The table works on a shallow copy of each row, so editing a cell doesn't change
## [param rows]. Use [signal cells_edited] to update your data. Values such as [Array],
## [Dictionary] and [Resource] are still shared with [param rows].
func set_rows(rows: Dictionary) -> void:
	_rows.clear()
	_is_sorted_order_outdated = true
	for row_id: Variant in rows:
		_rows[StringName(row_id)] = _copy_cells(rows[row_id])
	_rebuild_order()
	_keep_displayed_selection()
	if _edited_row != &"" and not _rows.has(_edited_row):
		_end_edit()

	_update_column_caches()

	_update_content_size()
	queue_redraw()
	_emit_state_signals()


## Sets the cell values of a row, by column ID ([StringName]). If the row doesn't exist, it is
## added, placed according to the current sorting and filtering. Otherwise, all its values are
## replaced, and the row stays in place until [method update_displayed_rows] is called. See also
## [method set_cell_value].
func set_row(row: StringName, cells: Dictionary) -> void:
	if _rows.has(row):
		_rows[row] = _copy_cells(cells)
		_is_sorted_order_outdated = true
		queue_redraw()
		return
	_rows[row] = _copy_cells(cells)
	var comparator := _get_row_comparator()
	if not _is_sorted_order_outdated:
		_sorted_order.insert(_sorted_order.bsearch_custom(row, comparator, false), row)
	if _is_row_kept_by_filter(row):
		if comparator.is_valid():
			_order.insert(_order.bsearch_custom(row, comparator, false), row)
		else:
			_order.append(row)
		_is_order_changed = true
	_update_content_size()
	queue_redraw()
	_emit_state_signals()


## Removes a row. If it was active or selected, it no longer is.
func remove_row(row: StringName) -> void:
	if not _rows.has(row):
		return
	if row == _edited_row:
		_end_edit()
	_rows.erase(row)
	_sorted_order.erase(row)
	if _order.has(row):
		_order.erase(row)
		_is_order_changed = true
	if _selected_rows.erase(row):
		_is_selection_changed = true
		if _selected_rows.is_empty():
			_selected_columns = []
	if _active_row == row:
		_active_row = &""
		_active_column = &""
	_update_content_size()
	queue_redraw()
	_emit_state_signals()


## Removes all rows. Columns are kept.
func clear_rows() -> void:
	set_rows({ })


## Returns [code]true[/code] if the row exists, even if it is filtered out.
func has_row(row: StringName) -> bool:
	return _rows.has(row)


## Returns a copy of the cell values of a row, by column ID.
func get_row(row: StringName) -> Dictionary:
	return _rows.get(row, { }).duplicate()


## Returns the IDs of all rows, in the order they were added.
func get_rows() -> Array[StringName]:
	return _rows.keys()


## Sorts and filters the rows again. Rows don't move when their values change, to stay in place
## while the user edits them. Call this method to update their position.
func update_displayed_rows() -> void:
	_is_sorted_order_outdated = true
	_update_displayed_rows()


## Returns [code]true[/code] if the row has a value for that column, even [code]null[/code].
func has_cell(row: StringName, column: StringName) -> bool:
	return _rows.has(row) and _rows[row].has(column)


## Returns the value of a cell, or [code]null[/code] if it doesn't exist.
func get_cell_value(row: StringName, column: StringName) -> Variant:
	if not has_cell(row, column):
		return null
	return _rows[row][column]


## Sets the value of a cell. Does not emit [signal cells_edited].
func set_cell_value(row: StringName, column: StringName, value: Variant) -> void:
	if not _rows.has(row):
		return
	_rows[row][column] = value
	if column == sort_column:
		_is_sorted_order_outdated = true
	queue_redraw()


## Starts editing the selected cells from the active one, or only the given cell if it isn't active
## yet: it then becomes the only selected one. Returns [code]false[/code] if the cell can't be
## edited or its column has no editor, without emitting [signal cell_activated]. See
## [method DataTableColumn.is_cell_editable].
func edit_cell(row: StringName, column: StringName) -> bool:
	if (row != _active_row or column != _active_column) and _order.has(row) and get_column(column):
		set_active_cell(row, column)
	var is_started := _start_editing(row, column)
	_emit_state_signals()
	return is_started


## Returns [code]true[/code] if a cell is being edited.
func is_editing() -> bool:
	return _edited_row != &""


## Ends the current edit and restores the value of the cell. This also happens when the row or the
## column being edited is removed.
func cancel_edit() -> void:
	_end_edit()
	_emit_state_signals()


## Puts the selected cells back to their default value, as the user does with
## [code]ui_text_delete[/code] or [code]ui_text_backspace[/code]. The table doesn't know this value:
## it only emits [signal cells_edited].
func reset_cells() -> void:
	_end_edit()
	if _active_row == &"" or _active_column == &"":
		return
	var columns_to_reset := _get_columns_edited_with(_active_row, _active_column)
	var edits: Array[Dictionary] = []
	for row in _get_rows_edited_with(_active_row, _active_column):
		for column in columns_to_reset:
			edits.append(_new_edit(row, column))
	_edit_cells(edits)


## Copies the selected cells to the clipboard, as lines of text whose fields are separated by tabs,
## as spreadsheets do. See [method DataTableColumn._get_copied_text]. The table also keeps the values
## of the cells, for [method paste].
func copy() -> void:
	if _active_row == &"" or _active_column == &"":
		return
	var columns_to_copy := _get_columns_edited_with(_active_row, _active_column)
	_copied_rows = []
	for row in _get_rows_edited_with(_active_row, _active_column):
		var copied_cells: Array[Dictionary] = []
		for column in columns_to_copy:
			copied_cells.append(_get_copied_cell(row, column))
		_copied_rows.append(copied_cells)
	var text := _to_tsv(_copied_rows)
	_copied_text = _with_unix_line_endings(text)
	_set_clipboard(text)


## Copies the selected cells, then puts them back to their default value, as with
## [method reset_cells].
func cut() -> void:
	copy()
	reset_cells()


## Pastes the clipboard in the selected cells, then selects the pasted cells.
## [br][br]
## The cells copied from this table keep their values, if the column accepts them: see
## [method DataTableColumn._can_hold]. Else, the column reads their text, as it does for what comes
## from another program: see [method DataTableColumn._parse_text]. Cells that accept neither don't
## change, and are in the refused ones of [signal cells_edited]. An empty text puts a cell back to its
## default value, unless the column accepts it.
## [br][br]
## The copied rows are repeated if the number of selected rows is a multiple of theirs. Otherwise, they
## are pasted once in the selected rows, then below the last one. So are the copied columns, to the
## right of the last one.
func paste() -> void:
	_end_edit()
	var copied_rows := _get_rows_to_paste()
	if copied_rows.is_empty() or _active_row == &"" or _active_column == &"":
		return
	var copied_column_count := 0
	for copied_cells in copied_rows:
		copied_column_count = maxi(copied_column_count, copied_cells.size())
	var rows := _get_pasted_ids(
		_get_rows_edited_with(_active_row, _active_column),
		_order,
		copied_rows.size(),
	)
	var columns_to_paste := _get_pasted_ids(
		_get_columns_edited_with(_active_row, _active_column),
		get_displayed_columns(),
		copied_column_count,
	)

	var edits: Array[Dictionary] = []
	var refused: Array[Dictionary] = []
	for row_idx in rows.size():
		var copied_cells := copied_rows[row_idx % copied_rows.size()]
		for column_idx in columns_to_paste.size():
			var copied_column_idx := column_idx % copied_column_count
			if copied_column_idx >= copied_cells.size():
				continue # This line of the text is shorter than the others.
			var edit := _new_edit(rows[row_idx], columns_to_paste[column_idx])
			if _set_pasted_value(edit, copied_cells[copied_column_idx]):
				edits.append(edit)
			else:
				refused.append(edit)

	if not rows.has(_active_row) or not columns_to_paste.has(_active_column):
		_active_row = rows[0]
		_active_column = columns_to_paste[0]
		_ensure_row_visible(_active_row)
		_ensure_col_visible(_active_column)
	_replace_selection(
		_get_selectable_rows(rows),
		columns_to_paste.filter(
			func(column: StringName) -> bool:
				return column != &"",
		),
	)
	queue_redraw()
	_emit_state_signals()
	_edit_cells(edits, refused)


## Moves the active cell, selects only this cell and scrolls to it. The active cell is the one that
## receives keyboard input. If either ID is empty, clears the active cell and the selection.
func set_active_cell(row: StringName, column: StringName) -> void:
	if row != &"" and column != &"" and _order.has(row) and get_column(column):
		_active_row = row
		_active_column = column
		_select_only(row, column)
		_ensure_row_visible(row)
		_ensure_col_visible(column)
	else:
		_active_row = &""
		_active_column = &""
		_select_only(&"", &"")
	queue_redraw()
	_emit_state_signals()


## Returns the row ID of the active cell.
func get_active_row() -> StringName:
	return _active_row


## Returns the column ID of the active cell.
func get_active_column() -> StringName:
	return _active_column


## Selects the given rows only. [param rows] is an [Array] of row IDs ([StringName]). The active cell
## doesn't move. Rows that aren't displayed are left out. With [constant SELECT_SINGLE], only the
## first row is selected, and with [constant SELECT_NONE], none. The selected columns don't change if
## the column of the active cell is one of them. Otherwise, it becomes the only one.
func set_selected_rows(rows: Array) -> void:
	_select_rows(_get_selectable_rows(rows))
	queue_redraw()
	_emit_state_signals()


## Returns the IDs of the selected rows, in display order.
func get_selected_rows() -> Array[StringName]:
	if _selected_rows.is_empty():
		return []
	return _order.filter(func(row: StringName) -> bool: return _selected_rows.has(row))


## Returns [code]true[/code] if the row is selected.
func is_row_selected(row: StringName) -> bool:
	return _selected_rows.has(row)


## Returns the IDs of the selected columns, in display order. Empty if no row is selected.
func get_selected_columns() -> Array[StringName]:
	return _selected_columns.duplicate()


## Selects all displayed rows. Requires [constant SELECT_MULTI]. If there is no active cell, the
## first cell of the first displayed row becomes active. The selected columns change as with
## [method set_selected_rows].
func select_all() -> void:
	if select_mode != SelectMode.SELECT_MULTI or _order.is_empty():
		return
	if _active_row == &"":
		_active_row = _order[0]
		_active_column = _columns[0].id if not _columns.is_empty() else &""
	_select_rows(_get_displayed_row_set())
	_ensure_row_visible(_active_row)
	_ensure_col_visible(_active_column)
	queue_redraw()
	_emit_state_signals()


## Deselects all rows and columns. The active cell doesn't move.
func deselect_all() -> void:
	_replace_selection({ }, [])
	queue_redraw()
	_emit_state_signals()


## Returns the IDs of the rows left by the filter, in sorted order. This includes the rows that are
## scrolled out of view.
func get_displayed_rows() -> Array[StringName]:
	return _order.duplicate()


## Returns the ID of the row at [param at_position], in local coordinates.
func get_row_at_position(at_position: Vector2) -> StringName:
	if not Rect2(Vector2.ZERO, size).has_point(at_position):
		return &""
	var row_idx := _get_row_at_y(at_position.y)
	return _order[row_idx] if row_idx >= 0 else &""


## Returns the ID of the column at [param at_position], in local coordinates. Headers count as part
## of their column.
func get_column_at_position(at_position: Vector2) -> StringName:
	if not Rect2(Vector2.ZERO, size).has_point(at_position):
		return &""
	var col_idx := _get_col_at_x(at_position.x)
	return _columns[col_idx].id if col_idx >= 0 else &""


## Returns the [Rect2] of a cell in local coordinates, or an empty one if it is out of view.
func get_cell_rect(row: StringName, column: StringName) -> Rect2:
	var row_idx := _order.find(row)
	var col_idx := _get_column_index(column)
	if row_idx < 0 or col_idx < 0:
		return Rect2()
	var row_y := _get_row_y(row_idx)
	if row_y + _row_height <= _header_height or row_y >= size.y:
		return Rect2()
	var cell_x := _get_col_x_pos(col_idx)
	var width := _column_widths[col_idx]
	if cell_x + width <= _get_scrolled_columns_left(col_idx) or cell_x >= _get_visible_width():
		return Rect2()
	return Rect2(cell_x, row_y, width, _row_height)


## Returns the [Rect2] of a header in local coordinates, or an empty one if it is out of view.
func get_header_rect(column: StringName) -> Rect2:
	var col_idx := _get_column_index(column)
	if col_idx < 0 or not header_visible:
		return Rect2()
	var header_x := _get_col_x_pos(col_idx)
	var width := _column_widths[col_idx]
	if header_x + width <= _get_scrolled_columns_left(col_idx) or header_x >= _get_visible_width():
		return Rect2()
	return Rect2(header_x, 0.0, width, _header_height)


## Scrolls by the smallest amount that brings a cell into view.
func ensure_cell_visible(row: StringName, column: StringName) -> void:
	_ensure_row_visible(row)
	_ensure_col_visible(column)


## Returns the horizontal scroll bar.
## [br][br]
## [b]Warning:[/b] This is a required internal node, removing and freeing it may cause a crash. If
## you wish to hide it, use its [member CanvasItem.visible] property.
func get_h_scroll_bar() -> HScrollBar:
	return _scroll_container.get_h_scroll_bar()


## Returns the vertical scroll bar.
## [br][br]
## [b]Warning:[/b] This is a required internal node, removing and freeing it may cause a crash. If
## you wish to hide it, use its [member CanvasItem.visible] property.
func get_v_scroll_bar() -> VScrollBar:
	return _scroll_container.get_v_scroll_bar()


## Returns the [Font] of the cells, from the [code]font[/code] theme item.
func get_font() -> Font:
	return _font


## Returns the font size of the cells, from the [code]font_size[/code] theme item.
func get_font_size() -> int:
	return _font_size


## Returns the text [Color] of the cells, from the [code]font_color[/code] theme item.
func get_font_color() -> Color:
	return _font_color


## Returns the text [Color] of the cells that can't be edited because of their column, from the
## [code]font_readonly_color[/code] theme item.
func get_font_readonly_color() -> Color:
	return _font_readonly_color


## Returns the text [Color] of the selected cells, from the [code]font_selected_color[/code] theme
## item.
func get_font_selected_color() -> Color:
	return _font_selected_color


## Returns the horizontal space between the edges of a cell and its content, in pixels, from the
## [code]cell_margin[/code] theme item.
func get_cell_margin() -> int:
	return _cell_margin

#endregion


#region PRIVATE METHODS

# Unlike queue_redraw(), only draws the rows that come into view, and moves the others.
func _queue_scroll_redraw() -> void:
	_background_canvas.queue_redraw()
	_header_canvas.queue_redraw()
	for canvas in _cell_canvases:
		canvas.queue_redraw()
	_overlay.queue_redraw()


func _draw_backgrounds() -> void:
	var visible_width := _get_visible_width()
	var body := Rect2(0.0, _header_height, visible_width, maxf(0.0, size.y - _header_height))
	_clip_canvas(_background_canvas, body)
	_background_strip.position.y = _get_row_y(0)
	_background_strip.show_rows(
		_get_visible_row_range() if not _columns.is_empty() else Vector2i.ZERO,
		_row_height,
	)


# Has to be called at each draw, which resets the clipping.
func _clip_canvas(canvas: Node2D, rect: Rect2) -> void:
	RenderingServer.canvas_item_set_clip(canvas.get_canvas_item(), true)
	RenderingServer.canvas_item_set_custom_rect(canvas.get_canvas_item(), true, rect)


func _draw_header() -> void:
	if _columns.is_empty():
		return
	var frozen_width := _get_frozen_width()
	var visible_width := _get_visible_width()
	if _grid_color.a > 0.0:
		_draw_column_lines()
	if header_visible:
		if _header_style:
			_header_canvas.draw_style_box(_header_style, Rect2(0, 0, size.x, _header_height))
		_draw_header_column_range(
			_frozen_column_count,
			_columns.size(),
			frozen_width - _scroll_container.scroll_horizontal,
			frozen_width,
			visible_width,
		)
		if _frozen_column_count > 0:
			if _header_style:
				var frozen_rect := Rect2(0, 0, frozen_width, _header_height)
				_header_canvas.draw_style_box(_header_style, frozen_rect)
			_draw_header_column_range(0, _frozen_column_count, 0.0, 0.0, visible_width)
	# Under the cells, so that it doesn't hide the rectangle around the selected ones.
	if _frozen_column_count > 0:
		_header_canvas.draw_line(
			Vector2(frozen_width, 0),
			Vector2(frozen_width, minf(_get_row_y(_order.size()), size.y)),
			_grid_color.darkened(0.2),
			2.0,
		)


func _draw_overlay() -> void:
	if _selection_line_color.a > 0.0 and not _columns.is_empty():
		for rect in _get_selection_line_rects():
			_overlay.draw_rect(rect, _selection_line_color)
	if _focus_style and has_focus():
		_overlay.draw_style_box(_focus_style, Rect2(Vector2.ZERO, size))


# At the left of the selected rows, then under the headers of the selected columns.
func _get_selection_line_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for rows in _get_visible_row_groups(_selected_rows):
		var top := maxf(_get_row_y(rows.x), _header_height)
		var bottom := minf(_get_row_y(rows.y), size.y)
		if top < bottom:
			rects.append(Rect2(0.0, top, _SELECTION_LINE_WIDTH, bottom - top))
	if header_visible:
		var line_y := _header_height - _SELECTION_LINE_WIDTH
		for column in _selected_columns:
			var column_rect := _get_visible_column_rect(_get_column_index(column))
			if column_rect.has_area():
				var line_x := column_rect.position.x
				rects.append(Rect2(line_x, line_y, column_rect.size.x, _SELECTION_LINE_WIDTH))
	return rects


func _draw_column_lines() -> void:
	var bottom := minf(_get_row_y(_order.size()), size.y)
	if bottom <= _header_height:
		return
	var visible_width := _get_visible_width()
	for col_idx in _columns.size():
		var x := _get_col_x_pos(col_idx)
		if x >= _get_scrolled_columns_left(col_idx) and x < visible_width:
			_header_canvas.draw_line(Vector2(x, _header_height), Vector2(x, bottom), _grid_color)
	var last_idx := _columns.size() - 1
	var end_x := _get_col_x_pos(last_idx) + _column_widths[last_idx]
	if end_x > _get_scrolled_columns_left(last_idx) and end_x <= visible_width:
		_header_canvas.draw_line(Vector2(end_x, _header_height), Vector2(end_x, bottom), _grid_color)
	if _mouse_over_divider >= 0 and _mouse_over_divider < _columns.size():
		var divider_x := _get_col_x_pos(_mouse_over_divider) + _column_widths[_mouse_over_divider]
		var left := _get_scrolled_columns_left(_mouse_over_divider)
		if divider_x > left and divider_x <= visible_width:
			_header_canvas.draw_line(
				Vector2(divider_x, _header_height),
				Vector2(divider_x, bottom),
				_grid_color,
				3.0,
			)


func _draw_row_background(canvas: Node2D, row_idx: int) -> void:
	var rect := Rect2(0.0, 0.0, _get_visible_width(), _row_height)
	var style := _row_alternate_style if row_idx % 2 == 1 else _row_style
	if style:
		canvas.draw_style_box(style, rect)
	if _grid_color.a > 0.0:
		canvas.draw_line(Vector2(0.0, rect.end.y), rect.end, _grid_color)


func _update_theme_cache() -> void:
	_font_color = _get_color_item(&"font_color")
	_font_readonly_color = _get_color_item(&"font_readonly_color")
	_font_selected_color = _get_color_item(&"font_selected_color")
	_header_font_color = _get_color_item(&"header_font_color")
	_header_font_filtered_color = _get_color_item(&"header_font_filtered_color")
	_grid_color = _get_color_item(&"grid_color")
	_selection_line_color = _get_color_item(&"selection_line_color")
	_cell_margin = _get_constant_item(&"cell_margin")
	_font = _get_font_item(&"font")
	_header_font = _get_font_item(&"header_font")
	_font_size = _get_font_size_item(&"font_size")
	_header_font_size = _get_font_size_item(&"header_font_size")
	_baseline_offsets.clear()
	for shaped_texts in _shaped_texts:
		shaped_texts.clear()
	var row_height := _get_constant_item(&"row_height")
	_row_height = row_height if row_height > 0 else _font_size * 2
	_update_header_height()
	_update_column_widths()
	_sort_icon = _get_icon_item(&"sort_arrow")
	_filter_icon = _get_icon_item(&"filter")
	if _filter_line_edit:
		_filter_line_edit.right_icon = _filter_icon
	_panel_style = _get_style_item(&"panel")
	_focus_style = _get_style_item(&"focus")
	_header_style = _get_style_item(&"header")
	_header_hover_style = _get_style_item(&"header_hover")
	_row_style = _get_style_item(&"row")
	_row_alternate_style = _get_style_item(&"row_alternate")
	if not _row_alternate_style:
		_row_alternate_style = _row_style
	_selected_cell_style = _get_style_item(&"selected_cell")
	_active_cell_style = _get_style_item(&"active_cell")
	_active_cell_unfocused_style = _get_style_item(&"active_cell_unfocused")
	_missing_cell_style = _get_style_item(&"missing_cell")
	_update_content_size()
	queue_redraw()


func _update_header_height() -> void:
	var header_height := _get_constant_item(&"header_height")
	if not header_visible:
		_header_height = 0.0
	elif header_height > 0:
		_header_height = header_height
	else:
		_header_height = _header_font_size * 2
	if _scroll_container:
		_scroll_container.offset_top = _header_height
	queue_redraw()


func _get_color_item(item: StringName) -> Color:
	if has_theme_color_override(item):
		return get_theme_color(item)
	if has_theme_color(item, _THEME_TYPE):
		return get_theme_color(item, _THEME_TYPE)
	var fallback: Variant = _THEME_COLORS[item]
	return get_theme_color(fallback, &"Tree") if fallback is StringName else fallback


func _get_constant_item(item: StringName) -> int:
	if has_theme_constant_override(item):
		return get_theme_constant(item)
	if has_theme_constant(item, _THEME_TYPE):
		return get_theme_constant(item, _THEME_TYPE)
	return _THEME_CONSTANTS[item]


func _get_font_item(item: StringName) -> Font:
	if has_theme_font_override(item):
		return get_theme_font(item)
	if has_theme_font(item, _THEME_TYPE):
		return get_theme_font(item, _THEME_TYPE)
	return get_theme_font(_THEME_FONTS[item], &"Tree")


func _get_font_size_item(item: StringName) -> int:
	if has_theme_font_size_override(item):
		return get_theme_font_size(item)
	if has_theme_font_size(item, _THEME_TYPE):
		return get_theme_font_size(item, _THEME_TYPE)
	return get_theme_font_size(_THEME_FONT_SIZES[item], &"Tree")


func _get_icon_item(item: StringName) -> Texture2D:
	if has_theme_icon_override(item):
		return get_theme_icon(item)
	if has_theme_icon(item, _THEME_TYPE):
		return get_theme_icon(item, _THEME_TYPE)
	var tree_item: StringName = _THEME_ICONS[item]
	return get_theme_icon(tree_item, &"Tree") if tree_item else null


func _get_style_item(item: StringName) -> StyleBox:
	if has_theme_stylebox_override(item):
		return get_theme_stylebox(item)
	if has_theme_stylebox(item, _THEME_TYPE):
		return get_theme_stylebox(item, _THEME_TYPE)
	var tree_item: StringName = _THEME_STYLES[item]
	return get_theme_stylebox(tree_item, &"Tree") if tree_item else null


func _get_theme_property(
	kind: StringName,
	item: StringName,
	type: Variant.Type,
	hint_string: String,
	is_overridden: bool,
) -> Dictionary:
	var usage := PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_CHECKABLE
	if is_overridden:
		usage |= PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_CHECKED
	var hint := PROPERTY_HINT_NONE
	if type == TYPE_OBJECT:
		hint = PROPERTY_HINT_RESOURCE_TYPE
	elif hint_string:
		hint = PROPERTY_HINT_RANGE
	return {
		name = "theme_override_%s/%s" % [kind, item],
		type = type,
		hint = hint,
		hint_string = hint_string,
		usage = usage,
	}


func _setup_components() -> void:
	_double_click_timer = Timer.new()
	_double_click_timer.wait_time = _double_click_threshold / 1000.0
	_double_click_timer.one_shot = true
	_double_click_timer.timeout.connect(_on_double_click_timeout)
	add_child(_double_click_timer)

	_drag_scroll_timer = Timer.new()
	_drag_scroll_timer.wait_time = 0.05
	_drag_scroll_timer.timeout.connect(_on_drag_scroll_timeout)
	add_child(_drag_scroll_timer)

	_filter_line_edit = LineEdit.new()
	_filter_line_edit.visible = false
	_filter_line_edit.right_icon = _filter_icon
	_filter_line_edit.text_submitted.connect(_apply_filter)
	_filter_line_edit.editing_toggled.connect(_on_filter_editing_toggled)
	_filter_line_edit.focus_exited.connect(_on_filter_focus_exited)
	add_child(_filter_line_edit)

	_scroll_content = Control.new()
	_scroll_content.mouse_filter = MOUSE_FILTER_IGNORE

	# Its left margin moves both the viewport and the HScrollBar past the frozen
	# columns, while the container still catches wheel input over them.
	_scroll_panel_style = StyleBoxEmpty.new()

	_scroll_container = ScrollContainer.new()
	_scroll_container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scroll_container.offset_top = _header_height
	_scroll_container.mouse_filter = MOUSE_FILTER_PASS
	_scroll_container.focus_mode = FOCUS_NONE
	_scroll_container.add_theme_stylebox_override(&"panel", _scroll_panel_style)
	_scroll_container.add_child(_scroll_content)
	_scroll_container.sort_children.connect(_on_scroll_container_sorted)
	for scroll_bar: ScrollBar in [
		_scroll_container.get_h_scroll_bar(),
		_scroll_container.get_v_scroll_bar(),
	]:
		scroll_bar.focus_mode = FOCUS_NONE
		scroll_bar.value_changed.connect(_on_scroll_value_changed)
	add_child(_scroll_container)


func _set_columns(new_columns: Array[DataTableColumn]) -> void:
	var edited_column := get_column(_edited_column)
	for column in _all_columns:
		_unbind_column(column)
	_all_columns.clear()
	_column_by_id.clear()
	for column in new_columns:
		_bind_column(column, -1)
	_update_columns()
	if edited_column and get_column(_edited_column) != edited_column:
		_end_edit()
	if filter_column != &"" and not get_column(filter_column):
		_set_navigation(sort_column, sort_ascending, &"", "")
	_emit_state_signals()


func _bind_column(column: DataTableColumn, index: int) -> bool:
	if not column:
		return false
	var table := column.get_table()
	if table and table != self:
		push_error("The column \"%s\" is already in another table." % column.id)
		return false
	if _column_by_id.has(column.id):
		push_error("A column with the ID \"%s\" is already in the table." % column.id)
		return false
	column._table_id = get_instance_id()
	column.changed.connect(_on_column_changed.bind(column))
	_all_columns.insert(index if index >= 0 else _all_columns.size(), column)
	_column_by_id[column.id] = column
	column.update_cache()
	return true


func _unbind_column(column: DataTableColumn) -> void:
	column._table_id = 0
	column.changed.disconnect(_on_column_changed)


func _update_columns() -> void:
	var frozen_columns: Array[DataTableColumn] = []
	var scrollable_columns: Array[DataTableColumn] = []
	for column in _all_columns:
		if column.visible:
			(frozen_columns if column.frozen else scrollable_columns).append(column)
	_columns = frozen_columns + scrollable_columns
	_frozen_column_count = frozen_columns.size()
	_column_index_by_id.clear()
	for i in _columns.size():
		_column_index_by_id[_columns[i].id] = i
	if _active_column != &"" and not _column_index_by_id.has(_active_column):
		_active_row = &""
		_active_column = &""
	_replace_selection(
		_selected_rows,
		get_displayed_columns().filter(
			func(column: StringName) -> bool:
				return _selected_columns.has(column),
		),
	)
	if _edited_column != &"" and not _column_index_by_id.has(_edited_column):
		_end_edit()
	# The sort column, or how it sorts, may have changed.
	_is_sorted_order_outdated = true
	_update_cell_canvases()
	_update_column_widths()


func _update_cell_canvases() -> void:
	while _cell_canvases.size() > _columns.size():
		var canvas: Node2D = _cell_canvases.pop_back()
		_cell_strips.pop_back()
		_shaped_texts.pop_back()
		# Out of the tree, queue_free() goes to a tree that may never process it.
		if canvas.is_inside_tree():
			canvas.queue_free()
			_cells_layer.remove_child(canvas)
		else:
			canvas.free()
	while _cell_canvases.size() < _columns.size():
		var canvas := Node2D.new()
		canvas.draw.connect(_draw_column.bind(_cell_canvases.size()))
		var strip := VerticalStrip.new(_draw_cell.bind(_cell_canvases.size()))
		strip.show_behind_parent = true # The canvas draws the outlines of the cells.
		canvas.add_child(strip)
		_cell_strips.append(strip)
		_cells_layer.add_child(canvas)
		_cell_canvases.append(canvas)
		_shaped_texts.append({ })


func _update_column_widths() -> void:
	_column_widths.resize(_columns.size())
	var total_width := 0.0
	var total_ratio := 0.0
	for i in _columns.size():
		_column_widths[i] = _get_base_width(_columns[i])
		total_width += _column_widths[i]
		if _columns[i].expand:
			total_ratio += maxf(0.0, _columns[i].expand_ratio)
	_laid_out_width = _get_visible_width() if _scroll_container else 0.0
	var space_left := _laid_out_width - total_width
	if space_left > 0.0 and total_ratio > 0.0:
		for i in _columns.size():
			if _columns[i].expand:
				var ratio := maxf(0.0, _columns[i].expand_ratio) / total_ratio
				_column_widths[i] += floorf(space_left * ratio)
	_update_content_size()
	queue_redraw()


func _get_base_width(column: DataTableColumn) -> float:
	var width := column.width
	if width <= 0.0:
		width = _header_font.get_string_size(
			_get_title(column),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			_header_font_size,
		).x + _header_font_size * 2
	return maxf(width, column.min_width)


func _get_title(column: DataTableColumn) -> String:
	return column.title if not column.title.is_empty() else String(column.id).capitalize()


func _update_column_caches() -> void:
	for column in _all_columns:
		column.update_cache()


func _update_content_size() -> void:
	update_minimum_size()
	if not _scroll_container:
		return

	var frozen_width := _get_frozen_width()
	if _scroll_panel_style.content_margin_left != frozen_width:
		_scroll_panel_style.content_margin_left = frozen_width
	_scroll_container.horizontal_scroll_mode = (
		ScrollContainer.SCROLL_MODE_DISABLED
		if scroll_fit_content_width
		else ScrollContainer.SCROLL_MODE_AUTO
	)
	_scroll_container.vertical_scroll_mode = (
		ScrollContainer.SCROLL_MODE_DISABLED
		if scroll_fit_content_height
		else ScrollContainer.SCROLL_MODE_AUTO
	)

	var scrollable_width := 0.0
	for col_idx in range(_frozen_column_count, _columns.size()):
		scrollable_width += _column_widths[col_idx]
	_scroll_content.custom_minimum_size = Vector2(scrollable_width, _order.size() * _row_height)


func _get_minimum_size() -> Vector2:
	var minimum_size := Vector2.ZERO
	if scroll_fit_content_width:
		for column in _columns:
			minimum_size.x += _get_base_width(column)
	if scroll_fit_content_height:
		minimum_size.y = _header_height + _order.size() * _row_height
	return minimum_size


func _apply_scroll() -> void:
	_is_scroll_pending = true
	if not _scroll_container:
		return
	var vertical := roundi(_requested_scroll.x * _row_height)
	var horizontal := int(_requested_scroll.y)
	_scroll_container.scroll_vertical = vertical
	_scroll_container.scroll_horizontal = horizontal
	_is_scroll_pending = (
		_scroll_container.scroll_vertical != vertical
		or _scroll_container.scroll_horizontal != horizontal
	)
	_queue_scroll_redraw()


func _get_scrolled_columns_left(col_idx: int) -> float:
	return 0.0 if col_idx < _frozen_column_count else _get_frozen_width()


func _get_visible_width() -> float:
	var v_scroll_bar := _scroll_container.get_v_scroll_bar()
	return size.x - (v_scroll_bar.size.x if v_scroll_bar.visible else 0.0)


# Rows intersecting the body, as [first, end) indices into _order.
func _get_visible_row_range() -> Vector2i:
	if _row_height <= 0:
		return Vector2i.ZERO
	var vertical_scroll := _scroll_container.scroll_vertical
	var first_row_idx := floori(vertical_scroll / _row_height)
	var end_row_idx := ceili((vertical_scroll + size.y - _header_height) / _row_height)
	return Vector2i(first_row_idx, mini(end_row_idx, _order.size()))


func _get_row_y(row_idx: int) -> float:
	return _header_height + row_idx * _row_height - _scroll_container.scroll_vertical


func _get_column_index(col: StringName) -> int:
	return _column_index_by_id.get(col, -1)


func _get_page_row_count() -> int:
	return maxi(1, floori((size.y - _header_height) / _row_height) if _row_height > 0 else 10)


func _start_editing(row: StringName, col: StringName) -> bool:
	var column := get_column(col)
	if not column or not has_cell(row, col) or not _order.has(row):
		return false
	if not column.is_cell_editable(row):
		return false
	_end_edit()
	var editor := column._create_editor(row, get_cell_value(row, col))
	if not editor:
		return false

	_ensure_row_visible(row)
	_ensure_col_visible(col)
	_edited_row = row
	_edited_column = col
	_editor = editor
	add_child(editor)
	editor.tree_exiting.connect(_on_editor_tree_exiting.bind(editor))
	column._open_editor(editor, get_cell_rect(row, col))
	_scroll_container.mouse_filter = MOUSE_FILTER_IGNORE
	return true


func _end_edit() -> void:
	if _edited_row == &"":
		return
	var editor := _editor
	_edited_row = &""
	_edited_column = &""
	_editor = null
	_is_capturing_mouse = false
	_edit_preview = null
	_is_edit_previewed = false
	_scroll_container.mouse_filter = MOUSE_FILTER_PASS
	if is_instance_valid(editor):
		# Freed at the end of the frame rather than removed now: the edit can end in a signal of the
		# editor, such as the closing of its popup, which removing the editor would cut short.
		# Hidden at once, the editor gives up the focus, whose loss can call back the column, which
		# then finds no edit to end.
		editor.queue_free()
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner and (focus_owner == editor or editor.is_ancestor_of(focus_owner)):
			grab_focus()
		if editor is CanvasItem:
			(editor as CanvasItem).hide()
		elif editor is Window:
			(editor as Window).hide()
	queue_redraw()


# The editor leaves the tree with the table, which can't remove it then: the edit ends, and the
# editor is only freed.
func _on_editor_tree_exiting(editor: Node) -> void:
	if editor != _editor:
		return
	_editor = null
	editor.queue_free()
	_end_edit()


func _is_edited_column(column: DataTableColumn) -> bool:
	return _edited_column != &"" and get_column(_edited_column) == column


# Called by DataTableColumn.preview_edit().
func _preview_edit(column: DataTableColumn, value: Variant) -> void:
	if not _is_edited_column(column):
		return
	_edit_preview = value
	_is_edit_previewed = true
	queue_redraw()


# Called by DataTableColumn.commit_edit().
func _commit_edit(column: DataTableColumn, value: Variant) -> void:
	if not _is_edited_column(column):
		return
	var edits: Array[Dictionary] = []
	var refused: Array[Dictionary] = []
	var is_shared := column._can_hold(value)
	for column_id in _get_columns_edited_with(_edited_row, _edited_column):
		var can_hold := (
			column_id == _edited_column or (is_shared and get_column(column_id)._can_hold(value))
		)
		for row in _get_rows_edited_with(_edited_row, _edited_column):
			var edit := _new_edit(row, column_id)
			edit[&"new_value"] = value
			if can_hold:
				edits.append(edit)
			else:
				refused.append(edit)
	_end_edit()
	_edit_cells(edits, refused)


# The selected cells are edited together, and the others alone.
func _get_rows_edited_with(row: StringName, column: StringName) -> Array[StringName]:
	if _is_in_selection(row, column):
		return get_selected_rows()
	return [row]


func _get_columns_edited_with(row: StringName, column: StringName) -> Array[StringName]:
	if _is_in_selection(row, column):
		return get_selected_columns()
	return [column]


# One of the edits of cells_edited. Without new_value, the cell goes back to its default value.
func _new_edit(row: StringName, column: StringName) -> Dictionary:
	return { &"row": row, &"column": column, &"old_value": get_cell_value(row, column) }


# Edits the cells that can be, and emits cells_edited.
func _edit_cells(edits: Array[Dictionary], refused: Array[Dictionary] = []) -> void:
	var changes: Array[Dictionary] = []
	for edit in edits:
		var row: StringName = edit.row
		var column: StringName = edit.column
		var old_value: Variant = edit.old_value
		if not has_cell(row, column) or not get_column(column).is_cell_editable(row):
			refused.append(edit)
		elif not edit.has(&"new_value"):
			changes.append(edit)
		elif typeof(old_value) != typeof(edit.new_value) or old_value != edit.new_value:
			set_cell_value(row, column, edit.new_value)
			changes.append(edit)
	if not changes.is_empty() or not refused.is_empty():
		cells_edited.emit(changes, refused)


func _get_copied_cell(row: StringName, column: StringName) -> Dictionary:
	if not has_cell(row, column):
		return { &"text": "" }
	var value: Variant = get_cell_value(row, column)
	var text := "" if value == null else get_column(column)._get_copied_text(value)
	return { &"text": text, &"value": value }


# The copied cells, or those of the text that another program has put in the clipboard since.
func _get_rows_to_paste() -> Array[Array]:
	var text := _with_unix_line_endings(_get_clipboard())
	return _copied_rows if text == _copied_text else _parse_tsv(text)


# The IDs of the rows, or of the columns, to paste in. They are empty past the end of the table.
static func _get_pasted_ids(
	selected_ids: Array[StringName],
	displayed_ids: Array[StringName],
	copied_count: int,
) -> Array[StringName]:
	if selected_ids.size() % copied_count == 0:
		return selected_ids
	var ids := selected_ids.slice(0, copied_count)
	var next_idx := displayed_ids.find(ids.back()) + 1
	while ids.size() < copied_count:
		ids.append(displayed_ids[next_idx] if next_idx < displayed_ids.size() else &"")
		next_idx += 1
	return ids


# Returns false if the cell can't have what was copied.
func _set_pasted_value(edit: Dictionary, copied_cell: Dictionary) -> bool:
	edit[&"new_value"] = copied_cell.get(&"value", copied_cell.text)
	if edit.row == &"" or edit.column == &"":
		return false
	var column := get_column(edit.column)
	if copied_cell.has(&"value") and column._can_hold(copied_cell.value):
		return true
	var parsed_value: Variant = column._parse_text(copied_cell.text)
	if parsed_value != null:
		edit.new_value = parsed_value
		return true
	if copied_cell.text.is_empty():
		edit.erase(&"new_value")
		return true
	return false


# The last line only ends with a line break if it is empty. See _parse_tsv().
static func _to_tsv(rows: Array[Array]) -> String:
	var lines := PackedStringArray()
	for cells in rows:
		var fields := PackedStringArray()
		for cell: Dictionary in cells:
			var text: String = cell.text
			if text.contains("\t") or text.contains("\n") or text.contains("\""):
				text = "\"%s\"" % text.replace("\"", "\"\"")
			fields.append(text)
		lines.append("\t".join(fields))
	var tsv := "\n".join(lines)
	return tsv + "\n" if tsv.ends_with("\n") else tsv


# The cells of each line, which only have a text. Spreadsheets end the last line too.
static func _parse_tsv(text: String) -> Array[Array]:
	if text.is_empty():
		return []
	var rows: Array[Array] = [[]]
	var field_expression := RegEx.create_from_string(_TSV_FIELD)
	for field in field_expression.search_all(text.trim_suffix("\n")):
		var quoted_text := field.get_string(1).replace("\"\"", "\"")
		rows.back().append({ &"text": quoted_text + field.get_string(2) })
		var separator := field.get_string(3)
		if separator.is_empty():
			break
		if separator == "\n":
			rows.append([])
	return rows


static func _with_unix_line_endings(text: String) -> String:
	return text.replace("\r\n", "\n")


static func _set_clipboard(text: String) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
	else:
		_local_clipboard = text


static func _get_clipboard() -> String:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return DisplayServer.clipboard_get()
	return _local_clipboard


# Called by DataTableColumn.cancel_edit().
func _cancel_edit(column: DataTableColumn) -> void:
	if _is_edited_column(column):
		_end_edit()


# The cell counts as edited during the call, so that the column can preview and commit values. A
# handled left press that doesn't end the edit captures the mouse until the button is released.
func _send_cell_input(event: InputEvent, row: StringName, col: StringName) -> bool:
	var column := get_column(col)
	if not _is_capturing_mouse:
		if _editor or not column or not has_cell(row, col) or not _order.has(row):
			return false
		if not column.is_cell_editable(row):
			return false
		_edited_row = row
		_edited_column = col

	var value: Variant = _edit_preview if _is_edit_previewed else get_cell_value(row, col)
	var is_handled := column._cell_input(event, get_cell_rect(row, col), row, value)
	var mouse_button := event as InputEventMouseButton
	var is_left_button := mouse_button and mouse_button.button_index == MOUSE_BUTTON_LEFT
	if _edited_row == row and _edited_column == col and not _editor:
		if _is_capturing_mouse:
			if is_left_button and not mouse_button.pressed:
				_end_edit()
		elif is_handled and is_left_button and mouse_button.pressed:
			_is_capturing_mouse = true
		else:
			_end_edit()
	queue_redraw()
	return is_handled


func _queue_column_redraw(column: DataTableColumn) -> void:
	var col_idx := _get_column_index(column.id)
	if col_idx >= 0:
		_cell_strips[col_idx].invalidate()
		_cell_canvases[col_idx].queue_redraw()


func _draw_column(col_idx: int) -> void:
	if col_idx >= _columns.size():
		return
	var canvas := _cell_canvases[col_idx]
	var visible_rect := _get_visible_column_rect(col_idx)
	_clip_canvas(canvas, visible_rect)
	if not visible_rect.has_area():
		return
	var strip := _cell_strips[col_idx]
	strip.position = Vector2(_get_col_x_pos(col_idx), _get_row_y(0))
	strip.show_rows(_get_visible_row_range(), _row_height)

	var outline_style := _active_cell_style if has_focus() else _active_cell_unfocused_style
	if outline_style:
		for rect in _get_outline_rects(col_idx):
			canvas.draw_style_box(outline_style, rect)


func _draw_cell(canvas: Node2D, row_idx: int, col_idx: int) -> void:
	# A canvas may be drawn before the table updates its rows.
	if col_idx >= _columns.size() or row_idx >= _order.size():
		return
	var column := _columns[col_idx]
	var row := _order[row_idx]
	var cell_rect := Rect2(0.0, 0.0, _column_widths[col_idx], _row_height)
	var profiling_start := Time.get_ticks_msec() if _DEBUG_show_cell_draw_profiling else 0
	var is_active := row == _active_row and column.id == _active_column
	_drawn_column = column
	_drawn_column_idx = col_idx
	_drawn_canvas = canvas
	_is_drawn_cell_selected = not is_active and _is_cell_selected(row, column.id)
	_dispatch_cell_draw(canvas, cell_rect, row, column)
	if _selected_cell_style and _is_drawn_cell_selected:
		# The grid lines stay visible.
		var selected_rect := cell_rect.grow_individual(0.0, 0.0, -1.0, -1.0)
		canvas.draw_style_box(_selected_cell_style, selected_rect)
	if _DEBUG_show_cell_draw_profiling:
		var ms: float = (Time.get_ticks_msec() - profiling_start) / 1000.0
		canvas.draw_rect(cell_rect, Color(1.0, 0.0, 0.0, ms * 100), true)
	_drawn_column = null
	_drawn_column_idx = -1
	_drawn_canvas = null


func _dispatch_cell_draw(
	canvas: Node2D,
	cell_rect: Rect2,
	row: StringName,
	column: DataTableColumn,
) -> void:
	if not has_cell(row, column.id):
		if _missing_cell_style:
			canvas.draw_style_box(_missing_cell_style, cell_rect)
		return
	var value: Variant = get_cell_value(row, column.id)
	if _is_edit_previewed and row == _edited_row and column.id == _edited_column:
		value = _edit_preview
	_drawn_row = row
	_drawn_cell_rect = cell_rect
	column._draw_cell(canvas, cell_rect, row, value)


# The rectangles around the active cell and the cells selected with it, as this column shows them: a
# side where they go on in the next column, or in rows out of view, is moved out of view.
func _get_outline_rects(col_idx: int) -> Array[Rect2]:
	var rows: Dictionary[StringName, bool] = { _active_row: true }
	var outlined_columns: Array[StringName] = [_active_column]
	if _is_in_selection(_active_row, _active_column):
		rows = _selected_rows
		outlined_columns = _selected_columns
	var rects: Array[Rect2] = []
	if not outlined_columns.has(_columns[col_idx].id):
		return rects

	var left := _get_col_x_pos(col_idx)
	var right := left + _column_widths[col_idx]
	if col_idx > 0 and outlined_columns.has(_columns[col_idx - 1].id):
		left -= _row_height
	if col_idx + 1 < _columns.size() and outlined_columns.has(_columns[col_idx + 1].id):
		right += _row_height
	for row_group in _get_visible_row_groups(rows):
		var top := _get_row_y(row_group.x)
		rects.append(Rect2(left, top, right - left, _get_row_y(row_group.y) - top))
	return rects


# The groups of adjacent rows among these, as [first, end) indices into _order. Only looks at the
# visible rows, and at one more on each side.
func _get_visible_row_groups(rows: Dictionary[StringName, bool]) -> Array[Vector2i]:
	var groups: Array[Vector2i] = []
	var visible_rows := _get_visible_row_range()
	for row_idx in range(maxi(visible_rows.x - 1, 0), mini(visible_rows.y + 1, _order.size())):
		if not rows.has(_order[row_idx]):
			continue
		if groups.is_empty() or groups[-1].y != row_idx:
			groups.append(Vector2i(row_idx, row_idx))
		groups[-1].y += 1
	return groups


func _get_visible_column_rect(col_idx: int) -> Rect2:
	var column_x := _get_col_x_pos(col_idx)
	var left := maxf(column_x, _get_scrolled_columns_left(col_idx))
	var right := minf(column_x + _column_widths[col_idx], _get_visible_width())
	return Rect2(left, _header_height, maxf(0.0, right - left), maxf(0.0, size.y - _header_height))


# Called by DataTableColumn.draw_text().
func _draw_cell_text(
	column: DataTableColumn,
	rect: Rect2,
	text: String,
	color: Color,
	text_font: Font,
	text_alignment: int,
) -> Rect2:
	if column != _drawn_column:
		push_error(_DRAWING_ERROR)
		return Rect2()
	if not text_font:
		text_font = _font
	var area := _get_cell_content_area(rect)
	var ellipsis_width := text_font \
			.get_string_size("…", HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size) \
			.x
	if text.is_empty() or area.size.x < ellipsis_width:
		return Rect2()

	if color.a <= 0.0:
		if column.read_only or not column._is_cell_editable(_drawn_row):
			color = _font_readonly_color
		elif _is_drawn_cell_selected:
			color = _font_selected_color
		else:
			color = _font_color
	var alignment := (
		column.alignment if text_alignment == -1 else text_alignment as HorizontalAlignment
	)
	var key := [text, text_font]
	var shaped_texts := _shaped_texts[_drawn_column_idx]
	var line: TextLine = shaped_texts.get(key)
	if not line:
		line = TextLine.new()
		line.add_string(text, text_font, _font_size)
		line.text_overrun_behavior = _text_overrun_behavior
		if shaped_texts.size() >= _MAX_SHAPED_TEXTS:
			shaped_texts.clear()
		shaped_texts[key] = line
	# Setting the width trims the text again, even to the same width.
	if line.width != area.size.x:
		line.width = area.size.x
	line.alignment = alignment
	var baseline_y := _get_text_baseline_y(text_font, _font_size, area.position.y, area.size.y)
	var top_y := baseline_y - line.get_line_ascent()
	line.draw(_drawn_canvas.get_canvas_item(), Vector2(area.position.x, top_y), color)

	var width := minf(line.get_line_width(), area.size.x)
	var x := area.position.x
	if alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x += (area.size.x - width) / 2.0
	elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x = area.end.x - width
	return Rect2(x, top_y, width, line.get_size().y)


# Called by DataTableColumn.draw_icon().
func _draw_cell_icon(
	column: DataTableColumn,
	rect: Rect2,
	texture: Texture2D,
	icon_alignment: HorizontalAlignment,
	icon_modulate: Color,
	filter: CanvasItem.TextureFilter,
) -> Rect2:
	if column != _drawn_column:
		push_error(_DRAWING_ERROR)
		return Rect2()
	var area := _get_cell_content_area(rect)
	if not texture or texture.get_width() <= 0 or texture.get_height() <= 0 or not area.has_area():
		return Rect2()

	var texture_size := texture.get_size()
	var icon_size := texture_size * minf(area.size.x / texture_size.x, area.size.y / texture_size.y)
	var icon_position := area.position + (area.size - icon_size) / 2.0
	if icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
		icon_position.x = area.position.x
	elif icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		icon_position.x = area.end.x - icon_size.x
	var icon_rect := Rect2(icon_position, icon_size)
	if filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		_drawn_canvas.draw_texture_rect(texture, icon_rect, false, icon_modulate)
	else:
		var icon_canvas := _cell_strips[_drawn_column_idx].get_icon_canvas(_drawn_canvas, filter)
		texture.draw_rect(icon_canvas, icon_rect, false, icon_modulate)
	return icon_rect


func _get_cell_content_area(rect: Rect2) -> Rect2:
	var content := _drawn_cell_rect.grow_individual(-_cell_margin, 0.0, -_cell_margin, 0.0)
	if not rect.has_area() or not content.has_area():
		return Rect2()
	return rect.intersection(content)


# Measured on a reference text, so that all texts get the same baseline.
func _get_text_baseline_y(
	text_font: Font,
	text_font_size: int,
	rect_y: float,
	rect_height: float,
) -> float:
	var key := [text_font, text_font_size]
	if not _baseline_offsets.has(key):
		var reference_line := TextLine.new()
		reference_line.add_string("x", text_font, text_font_size)
		var ascent := reference_line.get_line_ascent()
		var descent := reference_line.get_line_descent()
		_baseline_offsets[key] = ascent - descent
	return rect_y + (rect_height + _baseline_offsets[key]) / 2.0


func _draw_header_cell(col_idx: int, cell_x: float, vis_w: float) -> void:
	var column := _columns[col_idx]
	var width := _column_widths[col_idx]
	var is_sorted := column.id == sort_column
	var is_hovered := column.id == _hovered_header_col
	if is_hovered and _header_hover_style:
		_header_canvas.draw_style_box(_header_hover_style, Rect2(cell_x, 0, width, _header_height))
	if _grid_color.a > 0.0:
		_header_canvas.draw_line(Vector2(cell_x, 0), Vector2(cell_x, _header_height), _grid_color)
		_header_canvas.draw_line(
			Vector2(cell_x, _header_height),
			Vector2(minf(cell_x + width, vis_w), _header_height),
			_grid_color,
		)

	var header_text := _get_title(column)
	var text_color := _font_readonly_color if column.read_only else _header_font_color
	if column.id == filter_column and not filter_text.is_empty():
		text_color = _header_font_filtered_color
		header_text += " (" + str(_order.size()) + ")"

	var show_sort_icon := _sort_icon != null and (is_sorted or (is_hovered and sorting_enabled))
	var text_width: float = width - _cell_margin
	var sort_icon_rect := Rect2()
	if show_sort_icon:
		sort_icon_rect = _get_sort_icon_rect(cell_x, width)
		text_width = sort_icon_rect.position.x - (cell_x + _cell_margin)
	var baseline_y := _get_text_baseline_y(_header_font, _header_font_size, 0.0, _header_height)
	_header_canvas.draw_string(
		_header_font,
		Vector2(cell_x + _cell_margin, baseline_y),
		header_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		text_width,
		_header_font_size,
		text_color,
	)

	if show_sort_icon:
		# Mirror it around its horizontal center line for ascending.
		if not is_sorted or (is_sorted and sort_ascending):
			_header_canvas.draw_set_transform(
				Vector2(0.0, sort_icon_rect.get_center().y * 2.0),
				0.0,
				Vector2(1.0, -1.0),
			)
		var is_icon_active := is_sorted or (is_hovered and _is_sort_icon_hovered)
		var icon_modulate := Color.WHITE if is_icon_active else Color(1.0, 1.0, 1.0, 0.5)
		_header_canvas.draw_texture_rect(_sort_icon, sort_icon_rect, false, icon_modulate)
		_header_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

	var divider_x := cell_x + width
	if col_idx < _columns.size() - 1 and divider_x < vis_w and _grid_color.a > 0.0:
		_header_canvas.draw_line(
			Vector2(divider_x, 0),
			Vector2(divider_x, _header_height),
			_grid_color,
			3.0 if _mouse_over_divider == col_idx else 1.0,
		)


func _draw_header_column_range(
	col_from: int,
	col_to: int,
	start_x: float,
	clip_left: float,
	vis_w: float,
) -> void:
	var hx := start_x
	for col_idx in range(col_from, col_to):
		var width := _column_widths[col_idx]
		if hx + width > clip_left and hx < vis_w:
			_draw_header_cell(col_idx, hx, vis_w)
		hx += width


func _start_filtering(col: StringName) -> void:
	if _filter_edited_column == col and _filter_line_edit.visible:
		return

	var col_idx := _get_column_index(col)
	var col_x := _get_col_x_pos(col_idx)
	var header_rect := Rect2(col_x, 0, _column_widths[col_idx], _header_height)
	_filter_edited_column = col
	_filter_line_edit.position = header_rect.position + Vector2(1, 1)
	_filter_line_edit.size = header_rect.size - Vector2(2, 2)
	_filter_line_edit.text = ""
	_filter_line_edit.visible = true
	_filter_line_edit.grab_focus()


func _apply_filter(search_key: String) -> void:
	if not _filter_line_edit.visible:
		return

	_filter_line_edit.visible = false
	if search_key.is_empty():
		_set_navigation(sort_column, sort_ascending, &"", "")
	else:
		_set_navigation(sort_column, sort_ascending, _filter_edited_column, search_key)
	_scroll_container.scroll_vertical = 0


func _set_navigation(
	new_sort_column: StringName,
	new_sort_ascending: bool,
	new_filter_column: StringName,
	new_filter_text: String,
) -> void:
	_is_navigation_batched = true
	sort_column = new_sort_column
	sort_ascending = new_sort_ascending
	filter_column = new_filter_column
	filter_text = new_filter_text
	_is_navigation_batched = false
	_update_navigation()


func _update_navigation() -> void:
	if not _is_navigation_batched:
		_update_displayed_rows()


func _update_displayed_rows() -> void:
	_rebuild_order()
	_keep_displayed_selection()
	_update_content_size()
	queue_redraw()
	_emit_state_signals()


func _rebuild_order() -> void:
	var rows: Array[StringName]
	var column := get_column(sort_column)
	if column:
		if _is_sorted_order_outdated:
			_sorted_order = _get_sorted_rows(column)
			_is_sorted_order_outdated = false
		rows = _sorted_order
	else:
		rows = _rows.keys()
	var order := rows.filter(_is_row_kept_by_filter)
	if order != _order:
		if _edited_row != &"" and order.find(_edited_row) != _order.find(_edited_row):
			_end_edit()
		_order = order
		_is_order_changed = true


func _is_row_kept_by_filter(row: StringName) -> bool:
	var column := get_column(filter_column)
	if not column or filter_text.is_empty():
		return true
	if not has_cell(row, filter_column):
		return false
	var filter_key := column._get_filter_text(_rows[row][filter_column])
	return filter_key.to_lower().contains(filter_text.to_lower())


func _get_sorted_rows(column: DataTableColumn) -> Array[StringName]:
	var rows: Array[StringName] = _rows.keys()
	var keys := rows.map(_get_row_sort_key.bind(column))
	var indices: Array[int] = []
	indices.assign(range(rows.size()))
	var ascending := sort_ascending
	indices.sort_custom(
		func(a: int, b: int) -> bool:
			var comparison := _compare_sort_keys(keys[a], keys[b])
			if comparison == 0:
				return a < b
			return comparison < 0 if ascending else comparison > 0
	)
	var sorted_rows: Array[StringName] = []
	sorted_rows.resize(rows.size())
	for i in indices.size():
		sorted_rows[i] = rows[indices[i]]
	return sorted_rows


func _get_row_comparator() -> Callable:
	var column := get_column(sort_column)
	if not column:
		return Callable()
	var ascending := sort_ascending
	return func(a: StringName, b: StringName) -> bool:
		var comparison := _compare_sort_keys(
			_get_row_sort_key(a, column),
			_get_row_sort_key(b, column),
		)
		return comparison < 0 if ascending else comparison > 0


func _get_row_sort_key(row: StringName, column: DataTableColumn) -> Variant:
	var value: Variant = _rows[row].get(column.id)
	return column._get_sort_key(value) if value != null else null


static func _compare_sort_keys(a: Variant, b: Variant) -> int:
	if a is String and b is String:
		return (a as String).naturalnocasecmp_to(b)
	if (a is float or a is int) and (b is float or b is int):
		return 0 if a == b else (-1 if a < b else 1)
	var a_rank: int = _SORT_KEY_RANKS.get(typeof(a), 2)
	var b_rank: int = _SORT_KEY_RANKS.get(typeof(b), 2)
	if a_rank != b_rank:
		return a_rank - b_rank
	match a_rank:
		2:
			return str(a).naturalnocasecmp_to(str(b))
		3:
			var a_array: Array = a
			var b_array: Array = b
			for i in mini(a_array.size(), b_array.size()):
				var comparison := _compare_sort_keys(a_array[i], b_array[i])
				if comparison != 0:
					return comparison
			return a_array.size() - b_array.size()
	return 0


static func _copy_cells(cells: Dictionary) -> Dictionary[StringName, Variant]:
	var copied_cells: Dictionary[StringName, Variant] = { }
	copied_cells.assign(cells)
	return copied_cells


func _get_col_at_x(x: float) -> int:
	var frozen_w := _get_frozen_width()
	var col_x := 0.0

	if x < frozen_w:
		for col_idx in _frozen_column_count:
			if x < col_x + _column_widths[col_idx]:
				return col_idx
			col_x += _column_widths[col_idx]
		return -1

	col_x = frozen_w - _scroll_container.scroll_horizontal
	for col_idx in range(_frozen_column_count, _columns.size()):
		var col_end := col_x + _column_widths[col_idx]
		if x >= maxf(col_x, frozen_w) and x < col_end:
			return col_idx
		col_x = col_end
	return -1


func _get_row_at_y(y: float) -> int:
	if y < _header_height or _row_height <= 0:
		return -1
	var row: int = floori((y - _header_height + _scroll_container.scroll_vertical) / _row_height)
	return row if row < _order.size() else -1


func _get_frozen_width() -> float:
	var w := 0.0
	for i in mini(_frozen_column_count, _columns.size()):
		w += _column_widths[i]
	return w


func _get_col_x_pos(col_idx: int) -> float:
	if col_idx < _frozen_column_count:
		var x := 0.0
		for i in col_idx:
			x += _column_widths[i]
		return x
	else:
		var x := _get_frozen_width() - _scroll_container.scroll_horizontal
		for i in range(_frozen_column_count, col_idx):
			x += _column_widths[i]
		return x


func _get_sort_icon_rect(cell_x: float, width: float) -> Rect2:
	var icon_size := _sort_icon.get_size()
	return Rect2(
		Vector2(
			cell_x + width - icon_size.x - _cell_margin,
			(_header_height - icon_size.y) / 2.0,
		),
		icon_size,
	)


func _get_sort_icon_col_at(mouse_pos: Vector2) -> int:
	if not sorting_enabled or not _sort_icon or mouse_pos.y >= _header_height:
		return -1
	var col_idx := _get_col_at_x(mouse_pos.x)
	if col_idx == -1:
		return -1
	var icon_rect := _get_sort_icon_rect(_get_col_x_pos(col_idx), _column_widths[col_idx])
	return col_idx if icon_rect.has_point(mouse_pos) else -1


# Assigned once, so that staying over a divider doesn't redraw the table.
func _check_mouse_over_divider(mouse_pos: Vector2) -> void:
	var divider_idx := -1
	if column_resizing_enabled and mouse_pos.y < _header_height:
		for col_idx in _columns.size():
			var divider_x := _get_col_x_pos(col_idx) + _column_widths[col_idx]
			if col_idx >= _frozen_column_count and divider_x <= _get_frozen_width():
				continue
			var divider_rect := Rect2(
				divider_x - _divider_width / 2.0,
				0,
				_divider_width,
				_header_height,
			)
			if divider_rect.has_point(mouse_pos):
				divider_idx = col_idx
				break
	_mouse_over_divider = divider_idx
	mouse_default_cursor_shape = CURSOR_HSPLIT if divider_idx != -1 else CURSOR_ARROW


func _update_tooltip(mouse_pos: Vector2) -> void:
	var new_row: StringName = &""
	var new_col: StringName = &""
	var new_tooltip := ""

	var col_idx := _get_col_at_x(mouse_pos.x)
	if col_idx == -1:
		if new_row != _tooltip_row or new_col != _tooltip_col:
			_tooltip_row = new_row
			_tooltip_col = new_col
			self.tooltip_text = new_tooltip
		return

	var col := _columns[col_idx].id
	if mouse_pos.y < _header_height:
		new_tooltip = _get_title(get_column(col))
		new_row = &"<header>"
		new_col = col
	else:
		var row_idx := _get_row_at_y(mouse_pos.y)
		if row_idx >= 0:
			new_row = _order[row_idx]
			new_col = col
			new_tooltip = get_column(col)._get_tooltip(new_row, get_cell_value(new_row, col))

	if new_row != _tooltip_row or new_col != _tooltip_col:
		_tooltip_row = new_row
		_tooltip_col = new_col
		self.tooltip_text = new_tooltip


func _ensure_row_visible(row: StringName) -> void:
	var row_idx := _order.find(row)
	if row_idx < 0:
		return

	var row_top := row_idx * _row_height
	var row_bottom := row_top + _row_height
	var viewport_height := _scroll_container.get_v_scroll_bar().page
	if row_top < _scroll_container.scroll_vertical:
		_scroll_container.scroll_vertical = floori(row_top)
	elif row_bottom > _scroll_container.scroll_vertical + viewport_height:
		_scroll_container.scroll_vertical = ceili(row_bottom - viewport_height)


func _ensure_col_visible(col: StringName) -> void:
	var col_idx := _get_column_index(col)
	if col_idx < 0 or col_idx < _frozen_column_count:
		return

	var col_scroll_pos := 0.0
	for i in range(_frozen_column_count, col_idx):
		col_scroll_pos += _column_widths[i]
	var col_scroll_end := col_scroll_pos + _column_widths[col_idx]
	var viewport_width := _scroll_container.get_h_scroll_bar().page

	if col_scroll_pos < _scroll_container.scroll_horizontal:
		_scroll_container.scroll_horizontal = floori(col_scroll_pos)
	elif col_scroll_end > _scroll_container.scroll_horizontal + viewport_width:
		if _column_widths[col_idx] <= viewport_width:
			_scroll_container.scroll_horizontal = ceili(col_scroll_end - viewport_width)
		else:
			_scroll_container.scroll_horizontal = floori(col_scroll_pos)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	var m_pos := event.position

	if _is_capturing_mouse:
		_send_cell_input(event, _edited_row, _edited_column)
	elif _is_dragging_selection:
		_drag_position = m_pos
		_extend_selection_to_mouse()
	elif _resizing_column != &"":
		var column := get_column(_resizing_column)
		var dragged_width := _resizing_start_width + m_pos.x - _resizing_start_pos
		var new_width := maxf(dragged_width, column.min_width)
		# Without changed, so that each motion doesn't also update the caches of the column.
		column.set_block_signals(true)
		column.width = new_width
		column.set_block_signals(false)
		_update_column_widths()
		column_resized.emit(_resizing_column, new_width)
	else:
		_check_mouse_over_divider(m_pos)
		if _mouse_over_divider == -1:
			var col_idx := _get_col_at_x(m_pos.x) if m_pos.y < _header_height else -1
			var hovered_col: StringName = _columns[col_idx].id if col_idx != -1 else &""
			_hovered_header_col = hovered_col
			_is_sort_icon_hovered = _get_sort_icon_col_at(m_pos) != -1
		else:
			_hovered_header_col = &""
			_is_sort_icon_hovered = false
		_update_tooltip(m_pos)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if _is_capturing_mouse:
		_send_cell_input(event, _edited_row, _edited_column)
	elif event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_handle_left_press(event)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_handle_other_press(event.position, event.button_index)
	else:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_handle_left_release()


func _handle_left_press(event: InputEventMouseButton) -> void:
	var m_pos := event.position
	var is_double_click := (
		_click_count == 1 and _double_click_timer.time_left > 0
		and _last_click_pos.distance_to(m_pos) < _click_position_threshold
	)

	if is_double_click:
		_click_count = 0
		_double_click_timer.stop()
		if m_pos.y < _header_height:
			_handle_header_double_click(m_pos)
		else:
			_handle_double_click(m_pos)
		return

	_click_count = 1
	_last_click_pos = m_pos
	_double_click_timer.start()

	if m_pos.y < _header_height:
		if not _filter_line_edit.visible and not _handle_header_click(m_pos):
			_emit_empty_click(m_pos, MOUSE_BUTTON_LEFT)
	else:
		_handle_cell_click(m_pos, event)

	if _mouse_over_divider >= 0:
		_resizing_column = _columns[_mouse_over_divider].id
		_resizing_start_pos = int(m_pos.x)
		_resizing_start_width = int(_get_base_width(get_column(_resizing_column)))


func _handle_left_release() -> void:
	_resizing_column = &""
	_is_dragging_selection = false
	_drag_scroll_timer.stop()


# Without a selection modifier, the press goes to the column first, once the cell is active and
# selected: if the column handles it, the other selected cells stay selected. Otherwise, the press
# may start to drag the selection.
func _handle_cell_click(mouse_pos: Vector2, event: InputEventMouseButton) -> void:
	_end_edit()

	var clicked_idx := _get_row_at_y(mouse_pos.y)
	var clicked_col_idx := _get_col_at_x(mouse_pos.x)
	if clicked_idx < 0 or clicked_col_idx == -1:
		_emit_empty_click(mouse_pos, MOUSE_BUTTON_LEFT)
		return

	var clicked_row := _order[clicked_idx]
	var clicked_col := _columns[clicked_col_idx].id
	var previous_row := _active_row
	var is_multi_select := select_mode == SelectMode.SELECT_MULTI
	var is_select_modifier := event.shift_pressed or event.ctrl_pressed or event.meta_pressed
	var is_extending := is_multi_select and event.is_shift_pressed() and _active_row != &""
	if not is_extending:
		_active_row = clicked_row
		_active_column = clicked_col
	_ensure_row_visible(clicked_row)
	_ensure_col_visible(clicked_col)

	if is_extending:
		_extend_selection_to(clicked_row, clicked_col)
		_start_dragging_selection(mouse_pos)
	elif is_multi_select and (event.is_ctrl_pressed() or event.is_meta_pressed()):
		_toggle_row_selection(clicked_row)
		if not _selected_rows.has(clicked_row) and not _selected_rows.is_empty():
			# The active cell stays in the selection, or goes back to the last row added to it.
			var is_still_selected := _selected_rows.has(previous_row)
			_active_row = previous_row if is_still_selected else _selected_rows.keys().back()
	elif is_select_modifier:
		_select_only(clicked_row, clicked_col)
	else:
		if not _selected_rows.has(clicked_row):
			_select_only(clicked_row, clicked_col)
		elif not _selected_columns.has(clicked_col):
			_select_column(clicked_col)
		if not _send_cell_input(event, clicked_row, clicked_col):
			_select_only(clicked_row, clicked_col)
			if is_multi_select:
				_start_dragging_selection(mouse_pos)
	queue_redraw()
	_emit_state_signals()
	cell_clicked.emit(clicked_row, clicked_col, mouse_pos, MOUSE_BUTTON_LEFT)


func _handle_other_press(mouse_pos: Vector2, button_index: MouseButton) -> void:
	if _editor:
		grab_focus() # The editor saves its text when it loses the focus.

	if mouse_pos.y < _header_height:
		var col_idx := _get_col_at_x(mouse_pos.x)
		if col_idx == -1:
			_emit_empty_click(mouse_pos, button_index)
			return
		_end_edit()
		header_clicked.emit(_columns[col_idx].id, mouse_pos, button_index)
		return

	var clicked_idx := _get_row_at_y(mouse_pos.y)
	var clicked_col_idx := _get_col_at_x(mouse_pos.x)
	if clicked_idx < 0 or clicked_col_idx == -1:
		_emit_empty_click(mouse_pos, button_index)
		return

	var clicked_row := _order[clicked_idx]
	var clicked_col := _columns[clicked_col_idx].id
	if button_index == MOUSE_BUTTON_RIGHT:
		_active_row = clicked_row
		_active_column = clicked_col
		if not _selected_rows.has(clicked_row):
			_select_only(clicked_row, clicked_col)
		elif not _selected_columns.has(clicked_col):
			_select_column(clicked_col)
		queue_redraw()
		_emit_state_signals()
	cell_clicked.emit(clicked_row, clicked_col, mouse_pos, button_index)


# The release ends the drag.
func _start_dragging_selection(mouse_pos: Vector2) -> void:
	_is_dragging_selection = true
	_drag_position = mouse_pos
	_drag_scroll_timer.start()


# Goes up to the cell under the mouse. Out of the table, it is the one that would be there, or the
# nearest one, and the table scrolls to it.
func _extend_selection_to_mouse() -> void:
	if _active_row == &"" or _columns.is_empty():
		return
	var row_idx := floori((_drag_position.y - _get_row_y(0)) / _row_height)
	var row := _order[clampi(row_idx, 0, _order.size() - 1)]
	var column := _columns[_get_nearest_column_index(_drag_position.x)].id
	_extend_selection_to(row, column)
	if not _is_selection_changed:
		return
	_ensure_row_visible(row)
	_ensure_col_visible(column)
	queue_redraw()
	_emit_state_signals()


func _get_nearest_column_index(x: float) -> int:
	for col_idx in _columns.size():
		if x < _get_col_x_pos(col_idx) + _column_widths[col_idx]:
			return col_idx
	return _columns.size() - 1


func _emit_empty_click(mouse_pos: Vector2, button_index: MouseButton) -> void:
	_emit_state_signals()
	empty_clicked.emit(mouse_pos, button_index)


func _handle_double_click(mouse_pos: Vector2) -> void:
	if mouse_pos.y < _header_height:
		return

	var row_idx := _get_row_at_y(mouse_pos.y)
	if row_idx >= 0:
		var row := _order[row_idx]
		var col_idx := _get_col_at_x(mouse_pos.x)
		if col_idx != -1:
			var col := _columns[col_idx].id
			set_active_cell(row, col)
			if not edit_cell(row, col):
				cell_activated.emit(row, col)


# Returns false if the click is on empty space.
func _handle_header_click(mouse_pos: Vector2) -> bool:
	for col_idx in _columns.size():
		var col_x := _get_col_x_pos(col_idx)
		if (
			mouse_pos.x >= col_x + _divider_width / 2.0
			and mouse_pos.x < col_x + _column_widths[col_idx] - _divider_width / 2.0
		):
			var col := _columns[col_idx].id
			_end_edit()
			if _get_sort_icon_col_at(mouse_pos) == col_idx:
				var ascending := not sort_ascending if sort_column == col else true
				_set_navigation(col, ascending, filter_column, filter_text)
			header_clicked.emit(col, mouse_pos, MOUSE_BUTTON_LEFT)
			return true
	return _mouse_over_divider >= 0 or _get_col_at_x(mouse_pos.x) != -1


func _handle_header_double_click(mouse_pos: Vector2) -> void:
	# Rapid clicks on the sort icon keep toggling the sort, not open the filter.
	if _get_sort_icon_col_at(mouse_pos) != -1:
		_handle_header_click(mouse_pos)
		return
	if not filtering_enabled:
		return
	_end_edit()
	var col_idx := _get_col_at_x(mouse_pos.x)
	if col_idx != -1:
		var col := _columns[col_idx].id
		_ensure_col_visible(col)
		_start_filtering(col)


func _handle_key_input(event: InputEventKey) -> void:
	var is_any_cell_active := _active_row != &"" and _active_column != &""
	if is_any_cell_active and _send_cell_input(event, _active_row, _active_column):
		accept_event()
		return

	# The cell that the arrows start from, as column and row indices.
	var start := Vector2i(_get_column_index(_active_column), _order.find(_active_row))
	if event.is_shift_pressed() and select_mode == SelectMode.SELECT_MULTI:
		start = _get_selection_corner()

	# EDIT CELL
	if event.is_action_pressed(&"ui_accept"):
		if not is_any_cell_active:
			return
		if not edit_cell(_active_row, _active_column):
			cell_activated.emit(_active_row, _active_column)

	# RESET THE SELECTED CELLS
	elif (
		event.is_action_pressed(&"ui_text_delete", false, true)
		or event.is_action_pressed(&"ui_text_backspace", false, true)
	):
		if not is_any_cell_active:
			return
		reset_cells()

	# COPY, CUT AND PASTE
	elif shortcut_keys_enabled and event.is_action_pressed(&"ui_copy", false, true):
		if not is_any_cell_active:
			return
		copy()
	elif shortcut_keys_enabled and event.is_action_pressed(&"ui_cut", false, true):
		if not is_any_cell_active:
			return
		cut()
	elif shortcut_keys_enabled and event.is_action_pressed(&"ui_paste", false, true):
		if not is_any_cell_active:
			return
		paste()

	# SELECT ALL ROWS
	elif event.is_action_pressed(&"ui_text_select_all"):
		if _order.is_empty() or select_mode != SelectMode.SELECT_MULTI:
			return
		select_all()

	# CANCEL THE DRAG, OR UNSELECT
	elif event.is_action_pressed(&"ui_cancel"):
		if _is_capturing_mouse:
			_end_edit()
		elif _selected_rows.is_empty() and _active_row == &"":
			return
		else:
			set_active_cell(&"", &"")

	# SELECT FOCUSED CELL
	elif event.is_action_pressed(&"ui_select"):
		if not is_any_cell_active or select_mode == SelectMode.SELECT_NONE:
			return
		if select_mode == SelectMode.SELECT_SINGLE and not _selected_rows.has(_active_row):
			_select_only(_active_row, _active_column)
		else:
			_toggle_row_selection(_active_row)

	# NAVIGATE TO FIRST ROW
	elif event.is_action_pressed(&"ui_home"):
		if _order.is_empty():
			return
		var new_row_idx := 0 if not _order.is_empty() else -1
		var new_col_idx := 0 if not _columns.is_empty() else -1
		_navigate_to(new_row_idx, new_col_idx, event)

	# NAVIGATE TO LAST ROW
	elif event.is_action_pressed(&"ui_end"):
		if _order.is_empty():
			return
		var new_row_idx := _order.size() - 1
		var new_col_idx := _columns.size() - 1
		_navigate_to(new_row_idx, new_col_idx, event)

	# NAVIGATE UP
	elif event.is_action_pressed(&"ui_up", true):
		if not is_any_cell_active:
			return
		_navigate_to(maxi(0, start.y - 1), start.x, event)

	# NAVIGATE DOWN
	elif event.is_action_pressed(&"ui_down", true):
		if not is_any_cell_active:
			return
		_navigate_to(mini(_order.size() - 1, start.y + 1), start.x, event)

	# NAVIGATE LEFT
	elif event.is_action_pressed(&"ui_left", true):
		if not is_any_cell_active:
			return
		_navigate_to(start.y, maxi(0, start.x - 1), event)

	# NAVIGATE RIGHT
	elif event.is_action_pressed(&"ui_right", true):
		if not is_any_cell_active:
			return
		_navigate_to(start.y, mini(_columns.size() - 1, start.x + 1), event)

	# NAVIGATE 1 PAGE UP
	elif event.is_action_pressed(&"ui_page_up", true):
		if not is_any_cell_active:
			return
		_navigate_to(maxi(0, start.y - _get_page_row_count()), start.x, event)

	# NAVIGATE 1 PAGE DOWN
	elif event.is_action_pressed(&"ui_page_down", true):
		if not is_any_cell_active:
			return
		var new_row_idx := mini(_order.size() - 1, start.y + _get_page_row_count())
		_navigate_to(new_row_idx, start.x, event)

	else:
		return

	queue_redraw()
	get_viewport().set_input_as_handled()


func _navigate_to(new_idx: int, new_col_idx: int, key_event: InputEventKey) -> void:
	var new_row := _order[new_idx] if new_idx >= 0 and new_idx < _order.size() else &""
	var new_col := (
		_columns[new_col_idx].id
		if (new_col_idx >= 0 and new_col_idx < _columns.size())
		else &""
	)
	var is_multi_select := select_mode == SelectMode.SELECT_MULTI
	if is_multi_select and key_event.is_shift_pressed() and _active_row != &"":
		_extend_selection_to(new_row, new_col)
	else:
		_active_row = new_row
		_active_column = new_col
		if not key_event.is_command_or_control_pressed():
			_select_only(new_row, new_col)

	if new_row != &"":
		_ensure_row_visible(new_row)
		_ensure_col_visible(new_col)


func _select_only(row: StringName, column: StringName) -> void:
	var rows: Dictionary[StringName, bool] = { }
	if row != &"" and column != &"" and select_mode != SelectMode.SELECT_NONE:
		rows[row] = true
	_replace_selection(rows, [column])


# The selected columns stay the same if the active one is among them.
func _select_rows(rows: Dictionary[StringName, bool]) -> void:
	if _active_column == &"" or _selected_columns.has(_active_column):
		_replace_selection(rows, _selected_columns)
	else:
		_replace_selection(rows, [_active_column])


# The selected rows stay the same.
func _select_column(column: StringName) -> void:
	_replace_selection(_selected_rows, [column])


# Selects the rows and the columns from the active cell to this one.
func _extend_selection_to(row: StringName, column: StringName) -> void:
	var rows: Dictionary[StringName, bool] = { }
	for selected_row in _get_range(_order, _active_row, row):
		rows[selected_row] = true
	_replace_selection(rows, _get_range(get_displayed_columns(), _active_column, column))


static func _get_range(
	ids: Array[StringName],
	from_id: StringName,
	to_id: StringName,
) -> Array[StringName]:
	var from_idx := maxi(ids.find(from_id), 0)
	var to_idx := maxi(ids.find(to_id), 0)
	return ids.slice(mini(from_idx, to_idx), maxi(from_idx, to_idx) + 1)


# The corner of the selection opposite to the active cell, as column and row indices. Where the
# active cell has selected cells on both sides, or isn't selected, it is the active cell itself.
func _get_selection_corner() -> Vector2i:
	var corner := Vector2i(_get_column_index(_active_column), _order.find(_active_row))
	if not _is_in_selection(_active_row, _active_column):
		return corner
	var left := _count_selected_cells(corner, Vector2i.LEFT)
	var right := _count_selected_cells(corner, Vector2i.RIGHT)
	var above := _count_selected_cells(corner, Vector2i.UP)
	var below := _count_selected_cells(corner, Vector2i.DOWN)
	if left == 0 or right == 0:
		corner.x += right - left
	if above == 0 or below == 0:
		corner.y += below - above
	return corner


# Counts the adjacent cells in this direction, until one that isn't selected.
func _count_selected_cells(from: Vector2i, direction: Vector2i) -> int:
	var bounds := Rect2i(0, 0, _columns.size(), _order.size())
	var cell := from + direction
	var count := 0
	while bounds.has_point(cell) and _is_in_selection(_order[cell.y], _columns[cell.x].id):
		count += 1
		cell += direction
	return count


func _is_in_selection(row: StringName, column: StringName) -> bool:
	return _selected_rows.has(row) and _selected_columns.has(column)


# The cells edited with the active one: none of them if it isn't in the selection.
func _is_cell_selected(row: StringName, column: StringName) -> bool:
	return _is_in_selection(row, column) and _is_in_selection(_active_row, _active_column)


func _toggle_row_selection(row: StringName) -> void:
	var rows: Dictionary[StringName, bool] = _selected_rows.duplicate()
	if not rows.erase(row):
		rows[row] = true
	_select_rows(rows)


func _keep_displayed_selection() -> void:
	var displayed_rows := _get_displayed_row_set()
	var rows: Dictionary[StringName, bool] = { }
	for row in _selected_rows:
		if displayed_rows.has(row):
			rows[row] = true
	_replace_selection(rows, _selected_columns)
	if not displayed_rows.has(_active_row):
		_active_row = &""
		_active_column = &""


# Without rows, no column is selected either.
func _replace_selection(
	rows: Dictionary[StringName, bool],
	columns_to_select: Array[StringName],
) -> void:
	if rows.is_empty():
		columns_to_select = []
	if (
		columns_to_select == _selected_columns and rows.size() == _selected_rows.size()
		and rows.has_all(_selected_rows.keys())
	):
		return
	_selected_rows = rows
	_selected_columns = columns_to_select
	_is_selection_changed = true


# The rows that the select mode allows to select, among those displayed.
func _get_selectable_rows(rows: Array) -> Dictionary[StringName, bool]:
	var selectable_rows: Dictionary[StringName, bool] = { }
	if select_mode == SelectMode.SELECT_NONE:
		return selectable_rows
	var displayed_rows := _get_displayed_row_set()
	for row_id: Variant in rows:
		var row := StringName(row_id)
		if displayed_rows.has(row):
			selectable_rows[row] = true
			if select_mode == SelectMode.SELECT_SINGLE:
				break
	return selectable_rows


func _emit_state_signals() -> void:
	if _is_order_changed:
		_is_order_changed = false
		displayed_rows_changed.emit()
	if _is_selection_changed:
		_is_selection_changed = false
		selection_changed.emit()
	if _active_row != _signaled_active_row or _active_column != _signaled_active_column:
		_signaled_active_row = _active_row
		_signaled_active_column = _active_column
		active_cell_changed.emit(_active_row, _active_column)


func _get_displayed_row_set() -> Dictionary[StringName, bool]:
	var displayed_rows: Dictionary[StringName, bool] = { }
	for row in _order:
		displayed_rows[row] = true
	return displayed_rows

#endregion


#region SIGNAL CALLBACKS

func _on_resized() -> void:
	if _get_visible_width() != _laid_out_width:
		_update_column_widths()
	queue_redraw()


func _on_column_changed(column: DataTableColumn) -> void:
	_column_by_id.clear()
	for each_column in _all_columns:
		_column_by_id[each_column.id] = each_column
	_update_columns()
	column.update_cache()
	_emit_state_signals()


func _on_double_click_timeout() -> void:
	_click_count = 0


# Out of the table, the mouse keeps scrolling it even if it stays still.
func _on_drag_scroll_timeout() -> void:
	_extend_selection_to_mouse()


func _on_scroll_container_sorted() -> void:
	if _get_visible_width() != _laid_out_width:
		_update_column_widths()
	if _is_scroll_pending:
		_apply_scroll()
		_is_scroll_pending = false


func _on_scroll_value_changed(_value: float) -> void:
	if _editor:
		grab_focus() # The editor saves its text when it loses the focus.
		_end_edit()
	_queue_scroll_redraw()


func _on_filter_focus_exited() -> void:
	if _filter_line_edit.visible:
		_apply_filter(_filter_line_edit.text)


func _on_filter_editing_toggled(toggled_on: bool) -> void:
	if not toggled_on:
		# Discards the filter edits on `ui_cancel` (Escape). Submitting already applied them.
		_filter_line_edit.visible = false

#endregion


# The cells of one column, or the backgrounds of the rows, from top to bottom. Each row has its own
# canvas, so that scrolling only has to move the strip and to draw the rows that come into view, on
# the canvases of those that went out of view.
class VerticalStrip extends Node2D:
	# The row at an index is always drawn by the canvas at this index modulo their number.
	var _canvases: Array[Node2D] = []
	var _row_indices := PackedInt32Array() # By canvas. -1 for those without a row.
	var _shown_rows := -Vector2i.ONE # Negative if all rows have to be drawn again.
	var _draw_row: Callable
	# Canvas items that draw icons with a filter of their own, by canvas then by filter.
	var _icon_canvases: Dictionary[Node2D, Dictionary] = { }


	# draw_row takes a canvas, and the index of the row to draw at its origin.
	func _init(draw_row: Callable) -> void:
		_draw_row = draw_row


	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for canvas_by_filter: Dictionary in _icon_canvases.values():
				for icon_canvas: RID in canvas_by_filter.values():
					RenderingServer.free_rid(icon_canvas)


	func invalidate() -> void:
		_shown_rows = -Vector2i.ONE


	# Takes a range as [first, end) indices.
	func show_rows(rows: Vector2i, row_height: float) -> void:
		if rows == _shown_rows:
			return
		if rows.y - rows.x > _canvases.size():
			# One more, as scrolling can show two rows cut in half instead of a whole one.
			_add_canvases(rows.y - rows.x + 1 - _canvases.size())
			invalidate()
		if _shown_rows.x < 0:
			_row_indices.fill(-1)
			for canvas in _canvases:
				canvas.queue_redraw()
		for row_idx in range(rows.x, rows.y):
			if row_idx < _shown_rows.x or row_idx >= _shown_rows.y:
				var canvas_idx := row_idx % _canvases.size()
				_row_indices[canvas_idx] = row_idx
				_canvases[canvas_idx].position.y = row_idx * row_height
				_canvases[canvas_idx].queue_redraw()
		_shown_rows = rows


	# A child of the canvas, so that it is clipped and moved with it.
	func get_icon_canvas(canvas: Node2D, filter: CanvasItem.TextureFilter) -> RID:
		var canvas_by_filter: Dictionary = _icon_canvases.get_or_add(canvas, { })
		if not canvas_by_filter.has(filter):
			var icon_canvas := RenderingServer.canvas_item_create()
			RenderingServer.canvas_item_set_parent(icon_canvas, canvas.get_canvas_item())
			RenderingServer.canvas_item_set_default_texture_filter(
				icon_canvas,
				int(filter) as RenderingServer.CanvasItemTextureFilter,
			)
			canvas_by_filter[filter] = icon_canvas
		return canvas_by_filter[filter]


	func _add_canvases(count: int) -> void:
		for _count in count:
			var canvas := Node2D.new()
			canvas.draw.connect(_draw_canvas.bind(_canvases.size()))
			add_child(canvas)
			_canvases.append(canvas)
		_row_indices.resize(_canvases.size())


	func _draw_canvas(canvas_idx: int) -> void:
		var canvas := _canvases[canvas_idx]
		for icon_canvas: RID in _icon_canvases.get(canvas, { }).values():
			RenderingServer.canvas_item_clear(icon_canvas)
		if _row_indices[canvas_idx] >= 0:
			_draw_row.call(canvas, _row_indices[canvas_idx])
