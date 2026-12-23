<!--
SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)

SPDX-License-Identifier: MIT
-->

# Cell types

`cell_type.gd` is the base class. Its subclasses live in `cell_types/` and extend
their parent by path.

```text
CellType
├─ TextCellType
│  ├─ StringCellType
│  └─ StringNameCellType
├─ MultilineCellType
├─ NumericCellType
│  ├─ NumberCellType     calls TextCellType.create_editor()
│  ├─ RangeCellType
│  └─ MathCellType
│     └─ VectorCellType
├─ ThumbnailCellType
│  ├─ ResourceCellType
│  └─ PathCellType
├─ PopupMenuCellType     calls StringCellType.create_editor()
│  ├─ EnumCellType
│  │  ├─ InputNameCellType
│  │  └─ RegistryEntryCellType
│  └─ BitFlagsCellType
├─ BooleanCellType
├─ ColorCellType
└─ CollectionCellType    calls EnumCellType.parse_enum_hint_string(), ResourceCellType.get_label() / get_inline_summary()
```

`TextCellType`, `NumericCellType`, `MathCellType`, `ThumbnailCellType` and
`PopupMenuCellType` only share code: they are not in `CELL_TYPES_PRIORITY_LIST`,
so no column uses them.
