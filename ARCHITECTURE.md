<!--
SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)

SPDX-License-Identifier: MIT
-->

# YARD architecture

This document describes how the codebase is organized and the rules specific to each part of it. The contribution process and the conventions that apply to all code are in [CONTRIBUTING.md](CONTRIBUTING.md).

> [!WARNING]
> This document is maintained by hand and may lag behind the code. If something here doesn't match what you see, trust the code, and please [open an issue](https://github.com/elliotfontaine/yard-godot/issues/new?template=documentation.yml) or fix it in your pull request.

## Project structure

```r
addons/yard/
  plugin.gd                  # Plugin entry point
  registry.gd                # Runtime API (class_name Registry)
  Registry.cs                # C# wrapper
  editor_only/               # Editor-only code, not loaded at runtime
    namespace.gd             # Central import hub for all editor scripts
    registry_io.gd           # All Registry mutations (add, erase, sync, index)
    editor_inspector_plugin.gd
    editor_context_menu_plugin.gd
    editor_export_plugin.gd
    ui_scenes/               # Editor tab UI (scenes + scripts)
    classes/                 # Utility classes (ClassUtils, Compat, FuzzySearch, property columns...)
    lib/                     # Standalone libraries that YARD carries (DataTable)
    assets/                  # Editor icons and images
    locale/                  # Translations (.po / .pot)
    shortcuts/               # Shortcut resources
test/
  project/test_project.godot # Strict project settings used by CI
example/                     # Example project for manual testing, including the Godomon dataset
```

The runtime surface is intentionally minimal: `registry.gd` and `Registry.cs` only. Everything else is editor-only and can be excluded from exported projects.

`Registry.cs` mirrors the public API of `registry.gd`. Any change to that API must be made in both files.

## Editor/runtime boundary

Nothing under `editor_only/` may be referenced from `registry.gd` or `Registry.cs`.

## `Registry` does not write itself

`RegistryIO` is the only writer. `Registry` exposes a read-only API at runtime. All mutations (add/erase/rename entries, rebuild property index, directory sync) go through `RegistryIO`, whose methods are all `static`, receive a `Registry` as their first argument, and call `ResourceSaver.save(registry)` before returning.

## Python-like imports via `Namespace`

Editor scripts preload `namespace.gd` rather than using direct paths. When adding a new editor utility (script or scene), register it there first.

```gdscript
# registry_table_view.gd
@tool
extends PanelContainer

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const RegistryIO := Namespace.RegistryIO
const ClassUtils := Namespace.ClassUtils
const EditorThemeUtils := Namespace.EditorThemeUtils
const DataTable := Namespace.DataTable
const RegistryCacheData := Namespace.YardEditorCache.RegistryCacheData
```

Do not declare `class_name` on editor-only scripts. This avoids polluting Godot's user-facing class database.

The libraries under `lib/` are the exception to these imports: see below.

## Standalone libraries in `lib/`

`editor_only/lib/` holds libraries that YARD uses but that don't depend on it, such as `DataTable` in `lib/data_table/`. Each one is a folder that would work if copied into another project, at runtime as well as in the editor:

- Its scripts preload each other by paths relative to their folder (`preload("./data_table_column.gd")`), and never `namespace.gd`. YARD still imports them through `namespace.gd`.
- They reference nothing of YARD (`Registry`, `ClassUtils`...) nor of the editor (`EditorInterface`, editor icons...). YARD applies the editor's look from the outside, as `RegistryTableView` does with theme overrides on the table.
- Like the rest of `editor_only/`, they declare no `class_name`.

For `DataTable`, `data_table_independence_test.gd` checks the first two rules.

## UI layer architecture

The core display loosely follows the [Model-View-Adapter](https://en.wikipedia.org/wiki/Model%E2%80%93view%E2%80%93adapter) pattern:

- **Model**: `Registry` — the resource holding entries and the property index.
- **Adapter**: `RegistryTableView` — translates registry entries into rows and column
  configs, and calls `RegistryIO` when a cell is edited. This is where most
  registry-specific UI logic lives.
- **View**: `DataTable` — a generic spreadsheet, in `lib/data_table/`. Each row has a
  `StringName` ID and maps column IDs to `Variant` values. It has no knowledge of
  `Registry` or any YARD-specific logic. Keep it that way.

`RegistryEditor` sits above this as an application shell: it manages which
registries are open, handles file operations (open, close, recent), and owns the top
bar menus. It drives the MVA trio by setting `registry_table_view.current_registry`.

![Plugin UI architecture overview, highlighting the RegistryEditor, RegistryTableView and DataTable scenes](/etc/plugin_ui_architecture.png)

When working on a new feature, this layering tells you where to make the change:
registry display / editing logic belongs in `RegistryTableView`; spreadsheet rendering / cell editing
in `DataTable`; plugin-level operations (top-level menus, file I/O) in `RegistryEditor`.

## Sub-resource tree

`SubresourceTree`, under the list of registries, lists the properties of the current registry that
hold sub-resources. It only displays what `RegistryTableView` gives it: `subresource_tree` holds the
nodes, `subresource_tree_changed` reports a change, and `show_subresource_path()` opens a level.

`subresource_filter.gd` decides which properties are listed, and is the only place to change to list
more of them, or fewer. A property it leaves out can still be opened with **Show Sub-resources**, in
the menu of its column.

## Columns

`DataTable` never branches on value types. Each column is a `DataTableColumn` resource, whose
virtual methods draw, edit, sort, filter, copy and paste its cells (`_draw_cell()`,
`_create_editor()`, `_cell_input()`, `_get_sort_key()`, `_parse_text()`...). The registry table uses
the `PropertyColumn` subclasses under `classes/property_columns/`, one for each kind of property.

`PropertyColumnFactory.create_column()` builds the column of a property from its type and export
hint. It tries each script in `PRIORITY_LIST` and keeps the first whose static `matches()` accepts
the property. More specific columns come first in the list. Without a match, a plain
`PropertyColumn` shows the value as text.

Derived data (parsed hint strings, enum maps) is memoized with `PropertyColumn.get_cached()`,
until the table updates the caches of its columns. A column only produces a value: it calls
`commit_edit()`, `DataTable` gives it to the selected cells whose column accepts it in `_can_hold()`
and emits `cells_edited`, and `RegistryTableView` writes them as one undo action, with the type of
their property: an `int` becomes a `float` in a `float` property.

A pasted cell keeps the copied value if `_can_hold()` accepts it. Otherwise `_parse_text()` reads the
copied text, as it does for text from a spreadsheet, and the cell is refused if it can't. A column
must read the text that its own `_get_copied_text()` writes.

`DataTable` itself knows nothing about YARD, but property columns may.
`RegistryEntryColumn` reads the target registry through the runtime
`Registry` API. It must never call `RegistryIO`.

### Adding a property column

1. Create `property_columns/<name>_column.gd`, extending by path `property_column.gd` or the
   base of its family: `text_`, `numeric_`, `thumbnail_` or `popup_menu_column.gd`.
2. Implement the static `matches()` and override only the methods you need.
3. Register the script in `namespace.gd`.
4. Add it to `PRIORITY_LIST` in `property_column_factory.gd`, before any more
   generic column that would also match its properties.
