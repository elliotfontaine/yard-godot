<!--
SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)

SPDX-License-Identifier: MIT
-->

# DataTable rewrite plan

How `DataTable` becomes a standalone addon, phase by phase. Update this file at the end of each
phase: tick its tasks and write down what the next phases need to know. It is deleted with this
folder at the end of phase 4.

## Target API

The scripts in this folder are the target API: signatures and docstrings, nothing implemented.
Godot ignores the folder (`.gdignore`), so their classes aren't registered, and `.gitattributes`
leaves it out of Asset Library downloads.

- `data_table.gd`: the table, a `Control`.
- `data_table_column.gd`: `DataTableColumn`, one `Resource` per column. It describes the column,
  and draws, edits, sorts and filters its cells. It replaces both `ColumnConfig` and `CellType`.
- `data_table_text_column.gd` and `data_table_texture_column.gd`: the two columns shipped with the
  addon.

## Decisions

- **Theme**: the theme items are real theme overrides. The table lists `theme_override_*`
  properties in `_get_property_list()`, and falls back to the `DataTable` type of its theme, then
  to the `Tree` items. If that blocks, use plain exported properties instead.
- **Gray text**: `editable = false` doesn't gray the table. Text is grayed only by
  `DataTableColumn.read_only` and `_is_cell_editable()`, and a color passed to `draw_text()` wins.
- **Rows**: rows stay dictionaries, without a row class. `set_rows()` takes an untyped
  `Dictionary` and `set_selected_rows()` an untyped `Array`, and their docstrings say what they
  hold.
- **Shipped columns**: text and texture, nothing more. YARD doesn't have to use them.
- **Multi-cell editing** and copy/paste will live in the addon, after this rewrite (#56). The
  rewrite adds nothing for them.
- **`RegistryTableView`** stays YARD's adapter between registries and the table.
- **Names**: `DataTableColumn` keeps its name for now.
- **Columns** stay resources, so that they can be exported and saved in scenes. A column is local
  to the scene, so each instance of a scene gets its own columns. A column can only be in one
  table at a time: adding it to a second one is an error, rather than a silent copy. Godot 4.4
  shares the columns of a scene instanced from code, as they are in an array, so its second
  instance gets that error: duplicate the columns in code there. Setters that emit `changed`, so
  that the table updates when a property of a column changes, are left for later.
- **No `Tree`**: the table stays a custom `Control`. `CELL_MODE_CUSTOM` only covers drawing, and
  `Tree` has no column resizing, frozen columns, scroll setter or row multi-selection. It also
  costs about 17 KB per row of 8 columns, and its redraws grow with the number of rows.

## Method

- Change the current classes step by step: no parallel version, no switch-over. YARD works after
  every commit, and the extraction into an addon comes last.
- The phases are collected in the `datatable-rewrite` branch. Each phase has a short branch,
  merged into it by a pull request with the template. `main` gets the rewrite only at the end of
  phase 4, so that it can be dropped until then. Phase 0 went into `main` before this rule: its
  tests check the current behavior, and dropping the rewrite only takes deleting this folder.
- Every commit keeps YARD working and the suites green, in game and editor mode (see
  [CONTRIBUTING.md](../../../../../../CONTRIBUTING.md#testing-and-ci)). Run them once per phase with
  the strict `test/project/test_project.godot` too.
- No new table feature during phases 2 and 3, or it would be written twice. Bug fixes are fine.
- Each phase moves the docstrings it implements from this folder into the real scripts. When the
  implementation shows a flaw in the API, fix the API in the same commit.
- Commit types: mostly `refactor(table)`; `feat(table)` for the theme overrides and the shipped
  columns; `test(table)` and `docs(table)`.

## Phases

### Phase 0: prepare

- [x] Commit this folder as the spec, with `.gdignore` and without `.uid` files.
- [x] Control the view state that `registry_table_view_test.gd` reads from the editor cache.
- [x] Test editing then undoing, the view state kept per registry (sort and filter), and the
  selection in `RegistryTableView`. Its tests check YARD's behavior, so their expectations stay
  valid through every phase: only their calls to the table change.
- [x] Mutation pass on `data_table_test.gd`: break the table, check that a test fails, strengthen
  the tests that don't.

### Phase 1: theme (2 to 3 commits)

- [x] Replace `CellStyle` with theme items, falling back to the `Tree` items. `draw_text()` and
  `draw_icon()` take their final form.
- [x] Move the editor's look (`EditorThemeUtils`, `EditorFonts`, editor settings) into
  `RegistryTableView`, which applies theme overrides or a `Theme`.

### Phase 2: table API (5 to 6 commits)

One commit per group, which also updates `RegistryTableView` and `data_table_test.gd`:

- [ ] Rows: `set_data()` becomes `set_rows()` and its neighbors, with untyped dictionaries. This
  settles the row type issue of the test suite.
- [ ] Active cell and selection.
- [ ] Signals, as listed in `data_table.gd`.
- [ ] Scrolling and layout.
- [ ] Sort and filter as properties.

### Phase 3: columns (12 to 15 commits)

Cell types are static scripts today, never instantiated. They become `DataTableColumn` subclasses.

- [ ] The table calls the column instead of the cell type, and `ColumnConfig` forwards the calls to
  its `CellType`.
- [ ] `ColumnConfig` becomes `DataTableColumn`: a `Resource` with the properties and virtual
  methods of the API, the `commit_edit()` and `cancel_edit()` cycle, and `_cell_input()`. The
  fields specific to YARD (`type`, `property_hint`, `hint_string`, `class_string`) move to a YARD
  subclass, which still forwards to the static cell types.
- [ ] Port the cell types one family per commit, with their tests: text; numbers; vectors and
  matrices; booleans; colors; menus (enums, input actions, registry entries, bit flags);
  thumbnails (resources, paths), whose `EditorResourcePreview` code leaves the table; collections.
- [ ] Write the two shipped columns, text and texture.
- [ ] Delete `CellType` and the forwarding. `CELL_TYPES_PRIORITY_LIST` becomes a YARD factory that
  picks a column for a property, tested by today's `column_config_test.gd`.

### Phase 4: extract (2 to 3 commits)

- [ ] Decide first about class names. ARCHITECTURE.md forbids `class_name` in editor-only scripts.
  A standalone addon needs them, but YARD would then add four global names (`DataTable`...) to
  every project that installs it, which can collide with the project's own classes.
- [ ] Finish the decoupling: `data_table.gd` no longer uses `EditorInterface`, `EditorThemeUtils`,
  `EditorIcons`, `EditorFonts`, `YardLogger`, `ClassUtils`, `Compat` or `AnyIcon`.
- [ ] Move the table, the base column and the shipped columns to their own addon folder. YARD's
  columns stay in YARD.
- [ ] Add a test that fails if the addon references `res://addons/yard` or an editor class.
- [ ] Update ARCHITECTURE.md, whose cell type section describes static scripts, and the README of
  this folder's parent. Then delete this folder.

## Notes

What a phase found that the next ones need.

### Phase 0

- `data_table_test.gd` catches all 22 mutations tried on `data_table.gd` and on the color sort key.
  Three of them needed new checks: `set_data()` copying the rows, `select_all_rows()` with a
  filter, and the displayed rows after `add_row()`. A mutation that leaves a variable unused
  fails to compile under the strict warnings, which doesn't count as caught.
- `registry_table_view_test.gd` catches all 8 mutations tried on `registry_table_view.gd`: undo,
  the refresh after undo, the saved filter and sort, the inspection of the selected entry, and
  the edit menu's select all, invert and unselect.
- The view tests stand for a user edit by emitting the table's `cell_edited` signal, which keeps
  its name in the new API. They undo through
  `EditorUndoRedoManager.get_history_undo_redo()`, since scripts can't call its `undo()`. They
  wait 31 frames for the inspector, which the view updates once every 30 frames.
- Without a cached view state, the view sorts by string ID, so the shop shows elixir, potion,
  sword.
- In phase 2, the view tests keep their expectations. Only their calls to the table change:
  `set_selected_cell()`, `selected_rows`, `set_filter()`, `ordering_data()`, `get_filter_text()`
  and `get_all_columns()`.
- GdUnit's temporary folder is `user://tmp`, shared by every copy of the project. Two test runs at
  the same time break each other's `RegistryIO` tests.
- Running `registry_table_view_test.gd` alone prints two `Parse Error: Busy` for
  `registry_editor.tscn` before the tests start. It did before phase 0, and a full run doesn't.

### Phase 1

- Real theme overrides work: `_get_property_list()` lists them like those of a native control, and
  a scene saves only the ones that are set.
- The editor's look moved into `RegistryTableView` in the same commit as the theme items: as long
  as the table themed itself, its own overrides hid the theme in editor mode. The view applies it
  again 3 seconds after a theme or scale setting changes, once the editor has rebuilt its theme.
- `draw_text()` and `draw_icon()` are methods of `ColumnConfig`, in their final form. They call
  private methods of the table, which draw nothing unless the table is drawing a cell of that
  column. `get_table()` uses the instance ID that `set_columns()` gives each column.
- Content keeps `cell_margin` at the edges of the cell only: a rect inside the cell isn't shrunk.
  Cell types that split a cell (number and suffix, vector components, bit flags, thumbnails, the
  `&` of string names, the arrow of registry entries) leave their own gaps, in multiples of
  `cell_margin`. Right-aligned text now ends one margin from the edge instead of two, and long
  left-aligned text stops one margin before it.
- The spec gained `DataTable.cell_margin`, which columns need for those gaps. `draw_text()` and
  `draw_icon()` return an empty rect when they draw nothing, and `draw_icon()` keeps the margins.
- `draw_icon()` with a texture filter draws on a canvas item of its own, one per filter and per
  area (frozen cells or scrollable cells), clipped to that area. These canvas items draw over
  everything the table draws.
- For phase 2: the table paints over cells instead of clipping them, while the spec says drawing
  is clipped to the visible part of the column. Without a `row` style, which the `Tree` fallback
  doesn't give, scrolled cells show under the frozen columns. Drawing the scrollable cells on the
  content control of the `ScrollContainer`, which clips it, and passing that control as `canvas`,
  would fix it.
- Until phase 3, cell types reach the thumbnail cache through `get_table()`, and read the theme
  items of other types (`CheckBox`, `Editor`, `CodeEdit`, `EditorIcons`) themselves.
- `draw_text()` grays the text of read-only columns only: `_is_cell_editable()` comes with phase 3.
  A number drawn in the default color gets its suffix in `font_color`, even in a selected row.
  Phase 3 columns can use `is_row_selected()` instead.
- Private members keep a single underscore in the current files, like the existing ones.
- The leaks reported at exit are the same as before phase 1, in game and editor mode.
