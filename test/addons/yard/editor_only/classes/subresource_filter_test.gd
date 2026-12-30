# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT

extends GdUnitTestSuite
## The rule that chooses the properties of the sub-resource tree. The other suites only expect it
## to list resources with a script, and to leave out native ones that have a file of their own.

const Fixtures := preload("res://test/fixtures/fixtures.gd")
const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const SubresourceFilter := Namespace.SubresourceFilter

const PROPERTY := { &"name": "anything" }


func test_lists_resources_with_a_script() -> void:
	var potion: Resource = load(Fixtures.POTION_UID)
	assert_bool(SubresourceFilter.is_listed(PROPERTY, [potion])).is_true()


func test_lists_native_resources_saved_in_their_parent() -> void:
	assert_bool(SubresourceFilter.is_listed(PROPERTY, [Gradient.new()])).is_true()


func test_leaves_out_native_resources_with_a_file_of_their_own() -> void:
	var gradient: Resource = load(Fixtures.GRADIENT_UID)
	assert_bool(SubresourceFilter.is_listed(PROPERTY, [gradient, gradient])).is_false()


func test_a_single_resource_is_enough() -> void:
	var gradient: Resource = load(Fixtures.GRADIENT_UID)
	assert_bool(SubresourceFilter.is_listed(PROPERTY, [gradient, Gradient.new()])).is_true()


func test_leaves_out_scripts_saved_in_their_parent() -> void:
	assert_bool(SubresourceFilter.is_listed(PROPERTY, [GDScript.new()])).is_false()
