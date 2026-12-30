# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

class_name YardTestRoom
extends Resource
## Test fixture: a sub-resource of [YardTestDungeon] that holds others, some of its own class.

@export var title: String = ""
@export var loot: Array[YardTestItem]
@export var side_rooms: Array[YardTestRoom]
