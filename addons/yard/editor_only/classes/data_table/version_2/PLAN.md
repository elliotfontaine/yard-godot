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
  hold. `set_row()` adds a row or replaces it, like a dictionary does, so there is no `add_row()`
  or `update_row()`: an ID typed wrong shows up as an extra row, and `has_row()` is there for
  stricter code.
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

- [x] Rows: `set_data()` becomes `set_rows()` and its neighbors, with untyped dictionaries. This
  settles the row type issue of the test suite.
- [x] Active cell and selection.
- [x] Signals, as listed in `data_table.gd`.
- [x] Scrolling and layout.
- [x] Sort and filter as properties.

### Phase 3: columns (12 to 15 commits)

Cell types are static scripts today, never instantiated. They become `DataTableColumn` subclasses.

- [x] The table calls the column instead of the cell type, and `ColumnConfig` forwards the calls to
  its `CellType`.
- [x] The rest of the table API, which phase 2 left because it depends on the columns: `columns`,
  `add_column()`, `remove_column()`, `get_displayed_columns()` and `get_column_width()`; and for
  editing, `edit_cell()`, `is_editing()`, `cancel_edit()` and `editable`.
- [x] Clip the drawing of each cell to the visible part of its column, as `_draw_cell()` promises
  (see the notes of phase 1 and 2).
- [x] `ColumnConfig` becomes `DataTableColumn`: a `Resource` with the properties and virtual
  methods of the API, the `commit_edit()` and `cancel_edit()` cycle, and `_cell_input()`. The
  fields specific to YARD (`type`, `property_hint`, `hint_string`, `class_string`) move to a YARD
  subclass, which still forwards to the static cell types.
- [x] Port the cell types one family per commit, with their tests: text; numbers; vectors and
  matrices; booleans; colors; menus (enums, input actions, registry entries, bit flags);
  thumbnails (resources, paths), whose `EditorResourcePreview` code leaves the table; collections.
- [x] Write the two shipped columns, text and texture.
- [x] Delete `CellType` and the forwarding. `CELL_TYPES_PRIORITY_LIST` becomes a YARD factory that
  picks a column for a property, tested by today's `column_config_test.gd`.

### Phase 4: extract (2 to 3 commits)

- [x] Decide first about class names. ARCHITECTURE.md forbids `class_name` in editor-only scripts.
  A standalone addon needs them, but YARD would then add four global names (`DataTable`...) to
  every project that installs it, which can collide with the project's own classes.
- [x] Finish the decoupling: `data_table.gd` no longer uses `EditorInterface`, `EditorThemeUtils`,
  `EditorIcons`, `EditorFonts`, `YardLogger`, `ClassUtils`, `Compat` or `AnyIcon`.
- [x] Move the table, the base column and the shipped columns to their own addon folder. YARD's
  columns stay in YARD.
- [x] Add a test that fails if the addon references `res://addons/yard` or an editor class.
- [x] Update ARCHITECTURE.md, whose cell type section describes static scripts, and the README of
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

### Phase 2

- One commit per group, in the planned order. The view tests kept their expectations: only their
  calls to the table changed.
- `set_rows()` copies each row into a typed dictionary with `assign()`, which turns String keys
  into StringName on 4.4.1 and 4.8. It also applies the sort, so the view no longer sorts after it.
- The active cell and the selection only hold displayed rows: a filter or `set_rows()` drops the
  others, so an action on the selection can't reach a row the user doesn't see. `select_all()`
  still makes the first cell active when there is none, because the edit menu of the view needs an
  active row. The spec says both, and what `set_selected_rows()` does with each select mode.
- `_emit_state_signals()` emits `displayed_rows_changed`, `selection_changed` and
  `active_cell_changed` when their state has changed since its last call. Every public method and
  `_gui_input()` end with it, and click signals come after it.
- The view warns about read-only cells and cells without an editor on `cell_activated`, so the
  table no longer uses `YardLogger`.
- Behavior changes seen in YARD: a right click on a cell moves the active cell and selects its row
  unless it is selected, and on empty space it no longer clears the selection; filtering from a
  header keeps the sort; Escape in the filter field no longer moves the previous filter to the
  edited column.
- A scroll position set before the layout is applied again on the `sort_children` signal of the
  scroll container, so the view no longer waits a frame to restore it.
- Each sort and filter property sorts and filters the rows at once. `_set_navigation()` sets them
  together for the header clicks and the filter field. The view clears the rows before restoring
  the sort and filter of another registry, or the previous rows would be sorted up to four times.
- A filter on an unknown column keeps every row, and `set_columns()` clears a filter whose column
  is gone, as the table did before: a restored filter on a hidden column disappears. A sort on an
  unknown column is kept, also as before.
- Phase 2 also implemented the properties that no group listed but that only concern the table:
  `select_mode`, `header_visible`, `column_resizing_enabled`, `sorting_enabled`,
  `filtering_enabled` and `scroll_fit_content_*`. What depends on the columns went to phase 3.
- The clipping noted in phase 1 went to phase 3 too: the canvas that columns draw on belongs to
  `_draw_cell()`, and drawing cells on clipped child controls changes what the headers and the
  focus style draw over. YARD doesn't show the issue, as its `row` style is opaque.
- The tests click by calling `_gui_input()` with mouse events, on a table given top-left anchors
  and a size of 800 × 400: its `_ready()` anchors it to the full rect of its parent.

### Phase 3

- The commits follow the plan, with the columns API after the editing cycle, and two fixes found
  on the way. Each family of YARD's columns has its test file in `property_columns/`, whose tests
  edit through a table.
- `commit_edit()` emits `cell_edited` only if the value changed. A press that a column handles
  keeps the selection if its row is selected, and selects only its row otherwise. Replacing or
  removing the edited column, or removing the edited row, cancels the edit. The spec says so.
- Until the setters of the column emit `changed` (suggestion 4, left for later), changing `frozen`
  or `visible` of a column in a table needs `emit_changed()`.
- The table frees an editor at the end of the frame, hidden meanwhile, which releases the focus.
  It queues it in its own tree: the queue of a node out of the tree goes to the main `SceneTree`,
  which doesn't run under the editor launcher of the tests, and editors leaked. It doesn't remove
  it at once: `ColorPickerButton` uses its tree after emitting `popup_closed`, and Godot crashed.
  A callback checks that its editor is still in use with `is_queued_for_deletion()`.
- When the table leaves the tree during an edit, `remove_child()` is refused ("Parent node is
  busy"): the table ends the edit, without saving, on the `tree_exiting` signal of the editor.
- Each column draws on a `Node2D` of its own, clipped to the visible part of the column: a
  `Control` resets the clipping of its canvas item at each draw, a `Node2D` doesn't. The icons drawn
  with a filter go on child canvas items of the column. The frozen separator and the focus draw on
  an overlay above the columns. Columns read the theme of the table, not that of the canvas.
- `PropertyColumnFactory` replaces `CELL_TYPES_PRIORITY_LIST`, and the tests of
  `column_config_test.gd` went to `property_column_test.gd` and `property_column_factory_test.gd`.
  `ThumbnailColumn` keeps the thumbnails, so the table no longer uses `ClassUtils` or `AnyIcon`. For
  phase 4, the table and the base column still preload YARD's `namespace.gd`, and the table takes
  the `Search` icon of `EditorIcons`.
- A subclass can't declare again a constant of its parent: `const PropertyColumn` is declared by
  the first subclass of each family only.
- Behavior changes seen in YARD: a number that doesn't parse cancels the edit, and dragging an
  integer range saves an `int`; an empty color cell edits from black, and an empty bit flags cell
  draws and edits. YARD's text editors still save on Escape, while the shipped text column cancels.
- The shipped columns have no `class_name` until phase 4. Their tests subclass them to record what
  they draw.
- The leaks reported at exit are the same as before phase 1, in game and editor mode.

### Phase 4

- No `class_name`: YARD preloads the table, as the rest of `editor_only/`. The table is not an
  addon of its own but a folder of `editor_only/lib/`, for the standalone libraries that YARD
  carries. YARD's columns stay in `classes/property_columns/`.
- The table and its columns preload each other by relative paths. `PropertyColumn` declares the
  namespace, which its subclasses took from the base column until then.
- The filter field takes its icon from a new `filter` theme item, without fallback: the default
  theme has no search icon. `RegistryTableView` sets the `Search` icon of the editor. The spec
  says so.
- The tests of the table preload it rather than the namespace. `data_table_independence_test.gd`
  reads its scripts and fails on `res://`, `../`, an `Editor` class or a name of YARD, out of the
  license header.
- The public API of the implementation matches this spec, declaration by declaration, but for the
  constants that preload the scripts. The table lacked the introduction of its class description.
- `classes/markdownlabel` is another library that YARD carries, a candidate for `lib/`.
