<!--
SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)

SPDX-License-Identifier: MIT
-->

# Property columns

`property_column.gd` is the base class. It extends the `DataTableColumn` of the table, and its
subclasses live next to it and extend their parent by path.

```text
PropertyColumn           shows the value as text
├─ TextColumn            LineEdit editor
│  ├─ StringColumn
│  └─ StringNameColumn
├─ MultilineColumn       TextEdit editor
├─ NumericColumn         range, step and suffix of the hint
│  ├─ NumberColumn       LineEdit editor
│  │  └─ RangeColumn     drags a bar
│  └─ MathColumn         matrices, only drawn
│     └─ VectorColumn    one LineEdit per component
├─ ThumbnailColumn       thumbnails of the editor's resource previewer
│  ├─ ResourceColumn     Quick Open dialog
│  └─ PathColumn         EditorFileDialog
├─ PopupMenuColumn       PopupMenu under the cell, LineEdit of a custom value
│  ├─ EnumColumn
│  │  ├─ InputNameColumn
│  │  └─ RegistryEntryColumn
│  └─ BitFlagsColumn
├─ BooleanColumn         toggled by a click or Enter
├─ ColorColumn           the inspector's color picker
└─ CollectionColumn      calls EnumColumn.parse_enum_hint_string(), ResourceColumn.get_label() / get_inline_summary()
```

`TextColumn`, `NumericColumn`, `ThumbnailColumn` and `PopupMenuColumn` only share code: they are
not in `PropertyColumnFactory.PRIORITY_LIST`, so the factory never picks them.
