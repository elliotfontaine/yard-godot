<!--
SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)

SPDX-License-Identifier: MIT
-->

# DataTable

A spreadsheet control for Godot 4.4 and later. It displays rows of data in columns, which draw,
edit, sort, filter, copy and paste their cells. YARD shows its registries with it, but the table
depends neither on YARD nor on the editor.

| Script                         | What it is                                                   |
| ------------------------------ | ------------------------------------------------------------ |
| `data_table.gd`                | The control.                                                 |
| `data_table_column.gd`         | Base class of the columns. Extend it for a new kind of cell. |
| `data_table_text_column.gd`    | A column of text, edited in a `LineEdit`.                    |
| `data_table_texture_column.gd` | A column of textures.                                        |

The scripts are documented in their doc comments.

## Use

The scripts declare no `class_name`. Preload them:

```gdscript
const DataTable := preload("res://addons/yard/editor_only/lib/data_table/data_table.gd")
const DataTableTextColumn := preload(
	"res://addons/yard/editor_only/lib/data_table/data_table_text_column.gd"
)
```

In a copy of the folder in another project, you can instead add `class_name DataTable`,
`class_name DataTableColumn` and so on at the top of the scripts. The examples of the doc comments
use these names.

## Keeping it standalone

The scripts preload each other by relative paths, and name nothing of YARD or of the editor. See
"Standalone libraries in `lib/`" in [ARCHITECTURE.md](../../../../../ARCHITECTURE.md).
`data_table_independence_test.gd` checks it.
