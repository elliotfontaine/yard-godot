# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

class_name YardTestDungeon
extends Resource
## Test fixture: holds the kinds of resources that the sub-resource tree tells apart.

@export var rooms: Array[YardTestRoom]
@export var reward: YardTestItem
## A native resource with a file of its own, like an asset.
@export var palette: Gradient
## A native resource saved inside the dungeon.
@export var fog: Gradient
@export var tags: Array[StringName]
