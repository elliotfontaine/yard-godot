# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
extends Resource
## Base class for the columns of a [DataTable]. Draws, edits, sorts and filters their cells.
##
## Used as is, a column displays its values as read-only text. To support another type of cell,
## extend this class and override its virtual methods, which start with a single underscore. The
## associated [DataTable] calls them on an as-needed basis.
## [br][br]
## There is one instance per column, so member variables can hold its settings, its caches and the
## state of the current edit. This column draws a gauge that can be dragged:
## [codeblock]
## class_name GaugeColumn
## extends DataTableColumn
##
## @export var max_value: float = 100.0:
##     set(value):
##         max_value = value
##         emit_changed()
## @export var fill_color: Color = Color.SEA_GREEN:
##     set(value):
##         fill_color = value
##         emit_changed()
##
##
## func _draw_cell(canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
##     var ratio := clampf(value / max_value, 0.0, 1.0)
##     canvas.draw_rect(Rect2(rect.position, rect.size * Vector2(ratio, 1.0)), fill_color)
##     draw_text(rect, _get_text(value))
##
##
## func _cell_input(event: InputEvent, rect: Rect2, _row: StringName, _value: Variant) -> bool:
##     var mouse_event := event as InputEventMouse
##     if not mouse_event:
##         return false
##     var ratio := (mouse_event.position.x - rect.position.x) / rect.size.x
##     var new_value := clampf(ratio, 0.0, 1.0) * max_value
##     if mouse_event.button_mask & MOUSE_BUTTON_MASK_LEFT:
##         preview_edit(new_value)
##     else:
##         commit_edit(new_value)
##     return true
## [/codeblock]
## [b]Note:[/b] The table updates when a column emits [signal Resource.changed]. The properties of
## this class emit it when they are set, and the setters of the properties a script adds should call
## [method Resource.emit_changed] too, as in the example above.
## [br][br]
## [b]Note:[/b] A column can only be in one [DataTable] at a time: adding it to a second table fails
## with an error. To reuse a column, add a copy made with [method Resource.duplicate].
## [br][br]
## [b]Note:[/b] Scripts extending this class need the [annotation @GDScript.@tool] annotation for
## their cells to be drawn in the editor.

const DataTable := preload("./data_table.gd")

## Unique ID of the column in its table, and key of its values in the rows.
@export var id: StringName = &"":
	set(value):
		id = value
		emit_changed()
## Text of the header. If empty, uses [member id], capitalized.
@export var title: String = "":
	set(value):
		title = value
		emit_changed()
## Horizontal alignment of the text in the cells.
@export var alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT:
	set(value):
		alignment = value
		emit_changed()
## If [code]false[/code], the column is hidden.
@export var visible: bool = true:
	set(value):
		visible = value
		emit_changed()
## If [code]true[/code], the column is displayed before the others and doesn't scroll horizontally.
@export var frozen: bool = false:
	set(value):
		frozen = value
		emit_changed()
## If [code]true[/code], the user can't edit the cells, and [method draw_text] uses
## [method DataTable.get_font_readonly_color]. See also [method _is_cell_editable].
@export var read_only: bool = false:
	set(value):
		read_only = value
		emit_changed()

@export_group("Size")
## Width of the column, in pixels. If [code]0[/code], fits the header. Updated when the user resizes
## the column, without emitting [signal Resource.changed]: see [signal DataTable.column_resized].
@export var width: float = 0.0:
	set(value):
		width = value
		emit_changed()
## Minimum width of the column, in pixels.
@export var min_width: float = 50.0:
	set(value):
		min_width = value
		emit_changed()
## If [code]true[/code], the column grows to fill the space left in the table.
@export var expand: bool = false:
	set(value):
		expand = value
		emit_changed()
## Share of the space left that the column takes, relative to the other expanded columns.
@export var expand_ratio: float = 1.0:
	set(value):
		expand_ratio = value
		emit_changed()

var _table_id := 0


## Creates a column with the given ID and title. The column is local to the scene (see
## [member Resource.resource_local_to_scene]), so each instance of a scene gets its own columns.
func _init(p_id: StringName = &"", p_title: String = "") -> void:
	id = p_id
	title = p_title
	resource_local_to_scene = true


#region Virtual methods

## Virtual method which can be overridden to draw a cell, with the drawing methods of
## [param canvas], [method draw_text] and [method draw_icon]. [param rect] is in the coordinates of
## [param canvas], and drawing is clipped to the visible part of the column. The background, the
## grid and the selection are drawn by the table. By default, draws the text returned by
## [method _get_text].
## [br][br]
## [b]Note:[/b] The table keeps what is drawn while it scrolls. If it depends on something other than
## [param value], call [method queue_redraw] when that changes.
## [br][br]
## [b]Note:[/b] Use [param value] rather than [method DataTable.get_cell_value], as it can be a
## preview of the current edit. For the fonts and colors of the table, see [method get_table].
func _draw_cell(_canvas: CanvasItem, rect: Rect2, _row: StringName, value: Variant) -> void:
	draw_text(rect, _get_text(value))


## Virtual method which can be overridden to return the text that represents [param value]. It is
## what the default implementations draw, sort, filter and show as a tooltip. By default, returns
## [param value] converted to a [String], or an empty one if it is [code]null[/code].
func _get_text(value: Variant) -> String:
	return "" if value == null else str(value)


## Virtual method which can be overridden to return the key that sorts [param value]. Numbers are
## compared by value, and come before text. Text is compared in natural order, ignoring case:
## [code]"item 9"[/code] comes before [code]"Item 10"[/code]. An [Array] is compared element by
## element, with the same rules, and comes after text. Other types are compared as text. Not called
## for [code]null[/code], which comes first in ascending order. By default, returns numbers
## unchanged, and the text of [method _get_text] for other types.
func _get_sort_key(value: Variant) -> Variant:
	if value is int or value is float:
		return value
	return _get_text(value)


## Virtual method which can be overridden to return the text searched by
## [member DataTable.filter_text]. By default, returns the text of [method _get_text].
func _get_filter_text(value: Variant) -> String:
	return _get_text(value)


## Virtual method which can be overridden to return the tooltip of a cell. If empty, no tooltip is
## shown. By default, returns the text of [method _get_text].
func _get_tooltip(_row: StringName, value: Variant) -> String:
	return _get_text(value)


## Virtual method which can be overridden to prevent some cells from being edited. Their text is
## then drawn with [method DataTable.get_font_readonly_color] by [method draw_text]. Not called if
## [member read_only] is [code]true[/code]. By default, returns [code]true[/code].
func _is_cell_editable(_row: StringName) -> bool:
	return true


## Virtual method which can be overridden to handle input on an editable cell: left mouse button
## presses, mouse events while the cell captures the mouse, and key presses while the cell is
## active. Return [code]true[/code] to prevent the table from handling the event too. The position
## of mouse events and [param rect] are local to the table. [param value] can be a preview of the
## current edit, as in [method _draw_cell].
## [br][br]
## Before passing a press, the table makes the cell active. If the cell isn't selected yet, the
## table selects only its column, and only its row unless the row is already selected. If the method
## returns [code]true[/code], the selection stays as it is, and the edit changes all the selected
## cells that can hold the value. If it returns [code]false[/code], the press is a normal click,
## which selects only this cell. Presses with [kbd]Shift[/kbd], [kbd]Ctrl[/kbd] or [kbd]Meta[/kbd]
## and double-clicks are not passed.
## [br][br]
## Returning [code]true[/code] for a press also starts an edit: the cell receives all mouse events
## until the button is released, even from outside of [param rect]. Call [method preview_edit] and
## [method commit_edit] to change the value. The table cancels the edit if it is still going on
## after the release, or if [kbd]Escape[/kbd] is pressed. A press that ends the edit right away with
## [method commit_edit], like a click on a check box, captures nothing.
func _cell_input(_event: InputEvent, _rect: Rect2, _row: StringName, _value: Variant) -> bool:
	return false


## Virtual method which can be overridden to return the node that edits a cell, such as a
## [LineEdit] or a [PopupMenu]. The table adds it as a child, then hides it and frees it when the
## edit ends. If [code]null[/code], cells have no editor, which is the default.
## [br][br]
## Connect the signals of the node to [method commit_edit] and [method cancel_edit]:
## [codeblock]
## func _create_editor(_row: StringName, value: Variant) -> Node:
##     var line_edit := LineEdit.new()
##     line_edit.text = _get_text(value)
##     line_edit.text_submitted.connect(commit_edit)
##     line_edit.focus_exited.connect(cancel_edit)
##     return line_edit
## [/codeblock]
## [b]Note:[/b] If the value is picked outside of the table, such as in a file dialog, return an
## empty [Node]. The edit lasts until one of these methods is called.
## [br][br]
## [b]Note:[/b] [method commit_edit] and [method cancel_edit] end the current edit of the column,
## whichever it is. A callback that can run after its edit has ended, such as the timeout of a
## [Timer] or the confirmation of a dialog, must first check that its editor is still in use, with
## [code]is_instance_valid(editor) and not editor.is_queued_for_deletion()[/code].
func _create_editor(_row: StringName, _value: Variant) -> Node:
	return null


## Virtual method which can be overridden to place and focus [param editor], once it is in the tree.
## [param rect] is the cell, in the local coordinates of the table. By default, a [Control] covers
## the cell and grabs focus, and a [Popup] opens below the cell.
func _open_editor(editor: Node, rect: Rect2) -> void:
	var control := editor as Control
	if control:
		control.position = rect.position
		control.size = rect.size
		control.grab_focus()
		return
	var popup := editor as Popup
	var table := get_table()
	if popup and table:
		var bottom_left := table.get_screen_transform() * Vector2(rect.position.x, rect.end.y)
		popup.position = Vector2i(bottom_left)
		popup.popup()


## Virtual method which can be overridden to return the text that [method DataTable.copy] puts in the
## clipboard for [param value]. [method _parse_text] should be able to read it back. Not called for
## [code]null[/code], whose text is empty. By default, returns the text of [method _get_text].
func _get_copied_text(value: Variant) -> String:
	return _get_text(value)


## Virtual method which can be overridden to return whether the cells can have [param value], which
## comes from another cell of the table. If so, [method commit_edit] and [method DataTable.paste]
## give it to them as is. If not, an edit leaves them unchanged, and a paste gives the copied text
## to [method _parse_text]. By default, returns [code]false[/code].
func _can_hold(_value: Variant) -> bool:
	return false


## Virtual method which can be overridden to return the value that [param text], pasted in a cell,
## stands for, or [code]null[/code] if the cells can't have it. In that case, [method DataTable.paste]
## refuses the text, or puts the cell back to its default value if the text is empty. By default,
## returns [code]null[/code].
func _parse_text(_text: String) -> Variant:
	return null


## Virtual method which can be overridden to update any local caches. See [method update_cache].
func _update_cache() -> void:
	pass

#endregion


#region Editing

## Displays [param value] in the cell being edited, without saving it. The stored value is displayed
## again if the edit is canceled.
func preview_edit(value: Variant) -> void:
	var table := get_table()
	if table:
		table._preview_edit(self, value)


## Ends the edit and saves [param value] in the cell being edited. If it is selected, the other
## selected cells of this column get the value too, and so do those of another column if
## [method _can_hold] accepts it in both. Emits [signal DataTable.cells_edited] if a value changed
## or was refused. Does nothing if no cell of this column is being edited. During
## [method _cell_input], the cell that receives the event counts as edited.
## [br][br]
## [b]Note:[/b] [param value] is saved as is. Convert it first to the type your rows hold, such as
## an [int] for a number typed in a [LineEdit].
func commit_edit(value: Variant) -> void:
	var table := get_table()
	if table:
		table._commit_edit(self, value)


## Ends the edit and restores the stored value. Does nothing if no cell of this column is being
## edited.
func cancel_edit() -> void:
	var table := get_table()
	if table:
		table._cancel_edit(self)


## Returns [code]true[/code] if the user can edit the cell, according to
## [member DataTable.editable], [member read_only] and [method _is_cell_editable].
func is_cell_editable(row: StringName) -> bool:
	var table := get_table()
	return table != null and table.editable and not read_only and _is_cell_editable(row)

#endregion


#region Drawing helpers

## Draws a single line of text in [param rect], with the font size and margins of the table. Text
## that doesn't fit is trimmed with an ellipsis. Returns the area the text covers, for example to
## draw an icon next to it. The area is empty if nothing is drawn. Can only be called from
## [method _draw_cell].
## [br][br]
## If [param color] is fully transparent, uses the first color that applies:
## [method DataTable.get_font_readonly_color] if the column is [member read_only] or
## [method _is_cell_editable] returns [code]false[/code],
## [method DataTable.get_font_selected_color] if the cell is selected with the active one, or else
## [method DataTable.get_font_color]. If [param font] is [code]null[/code], uses
## [method DataTable.get_font]. If [param text_alignment] is [code]-1[/code], uses the
## [member alignment] of the column. Otherwise, it is a [enum HorizontalAlignment] constant.
func draw_text(
	rect: Rect2,
	text: String,
	color: Color = Color.TRANSPARENT,
	font: Font = null,
	text_alignment: int = -1,
) -> Rect2:
	var table := get_table()
	if not table:
		push_error("The column is not in a table.")
		return Rect2()
	return table._draw_cell_text(self, rect, text, color, font, text_alignment)


## Draws [param texture] in [param rect], within the margins of the table, scaled to fit with its
## aspect ratio kept. Returns the area it covers, for example to draw text next to it. The area is
## empty if nothing is drawn. Can only be called from [method _draw_cell].
func draw_icon(
	rect: Rect2,
	texture: Texture2D,
	icon_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	modulate: Color = Color.WHITE,
	filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_PARENT_NODE,
) -> Rect2:
	var table := get_table()
	if not table:
		push_error("The column is not in a table.")
		return Rect2()
	return table._draw_cell_icon(self, rect, texture, icon_alignment, modulate, filter)

#endregion


## Returns the associated [DataTable] node, or [code]null[/code] if there is none.
func get_table() -> DataTable:
	return instance_from_id(_table_id) as DataTable


## Updates the caches of the column, then redraws its cells. Override [method _update_cache] for a
## callback.
## [br][br]
## [b]Note:[/b] This is called automatically when the column is added to a table, when it emits
## [signal Resource.changed], when all rows are replaced, and when the theme or the language
## changes.
func update_cache() -> void:
	_update_cache()
	var table := get_table()
	if table:
		table.queue_redraw()


## Redraws the cells of the column, without the rest of the table. Does nothing if the column is
## hidden or not in a table.
func queue_redraw() -> void:
	var table := get_table()
	if table:
		table._queue_column_redraw(self)
