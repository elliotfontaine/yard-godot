# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

@tool
class_name DataTableTextColumn
extends DataTableColumn
## A [DataTable] column that displays text and edits it in a [LineEdit].
##
## Cells display the text returned by [method DataTableColumn._get_text]. The user edits a cell by
## double-clicking it, or by pressing [code]ui_accept[/code] while it is active. [kbd]Enter[/kbd] or
## a click elsewhere saves the text, and [kbd]Escape[/kbd] cancels the edit.
## [br][br]
## [b]Note:[/b] An edit saves a [String], whatever the type of the previous value.

## Text displayed in the cells whose text is empty, and in the empty [LineEdit]. It uses the
## [theme_item LineEdit.font_placeholder_color] of the theme of the table.
@export var placeholder_text: String = ""
