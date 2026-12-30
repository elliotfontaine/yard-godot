# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

class_name YardTestShrine
extends YardTestRoom
## Test fixture: a room that holds a resource in a property the other rooms don't have.

@export var offering: YardTestItem
