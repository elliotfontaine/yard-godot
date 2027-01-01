# SPDX-FileCopyrightText: 2025, Wagner Ferreira (WagnerGFX) <https://github.com/WagnerGFX/gdscript_utilities>
# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
extends Object
## Provides utility functions to handle types directly, instead of instances or variables.
##
## This class supports user-created [Script]s and Native Classes like [Object], [Resource] and [Node].
## [br]Scripts without class_name, such as inner classes or scripts generated at runtime, have no
## name of their own: they show as their first named ancestor, or as their native base class
## (like [RefCounted]), and methods that take a class name can't refer to them.
## [br]Only Native Classes exposed to GDScript are supported.

const Namespace := preload("res://addons/yard/editor_only/namespace.gd")
const Compat := Namespace.Compat

const _SCRIPT_BODY_EDITOR := "static func eval():
	var class_type = %s
	var _class_object : %s
	return class_type"

const _SCRIPT_BODY_RUNTIME := "static func eval(): return %s"

# The hints that give the types of the elements of a collection.
const _COLLECTION_HINTS: Array[PropertyHint] = [
	PROPERTY_HINT_TYPE_STRING,
	PROPERTY_HINT_ARRAY_TYPE,
	PROPERTY_HINT_DICTIONARY_TYPE,
]

## Conversions applied by [method convert_implicitly]: value type -> declared types it converts to.
## Conversions to String are handled separately, for any value.
const _IMPLICIT_CONVERSIONS: Dictionary[Variant.Type, Array] = {
	TYPE_BOOL: [TYPE_INT],
	TYPE_INT: [TYPE_FLOAT, TYPE_BOOL],
	TYPE_FLOAT: [TYPE_INT],
	TYPE_STRING: [TYPE_STRING_NAME],
	TYPE_VECTOR2: [TYPE_VECTOR2I],
	TYPE_VECTOR2I: [TYPE_VECTOR2],
	TYPE_VECTOR3: [TYPE_VECTOR3I],
	TYPE_VECTOR3I: [TYPE_VECTOR3],
	TYPE_VECTOR4: [TYPE_VECTOR4I],
	TYPE_VECTOR4I: [TYPE_VECTOR4],
	TYPE_RECT2: [TYPE_RECT2I],
	TYPE_RECT2I: [TYPE_RECT2],
	TYPE_ARRAY: [
		TYPE_PACKED_BYTE_ARRAY,
		TYPE_PACKED_INT32_ARRAY,
		TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT32_ARRAY,
		TYPE_PACKED_FLOAT64_ARRAY,
		TYPE_PACKED_STRING_ARRAY,
		TYPE_PACKED_VECTOR2_ARRAY,
		TYPE_PACKED_VECTOR3_ARRAY,
		TYPE_PACKED_COLOR_ARRAY,
		TYPE_PACKED_VECTOR4_ARRAY,
	],
	TYPE_PACKED_BYTE_ARRAY: [TYPE_ARRAY],
	TYPE_PACKED_INT32_ARRAY: [
		TYPE_ARRAY,
		TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT32_ARRAY,
		TYPE_PACKED_FLOAT64_ARRAY,
	],
	TYPE_PACKED_INT64_ARRAY: [TYPE_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY],
	TYPE_PACKED_FLOAT32_ARRAY: [
		TYPE_ARRAY,
		TYPE_PACKED_INT32_ARRAY,
		TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT64_ARRAY,
	],
	TYPE_PACKED_FLOAT64_ARRAY: [
		TYPE_ARRAY,
		TYPE_PACKED_INT32_ARRAY,
		TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT32_ARRAY,
	],
	TYPE_PACKED_STRING_ARRAY: [TYPE_ARRAY],
	TYPE_PACKED_VECTOR2_ARRAY: [TYPE_ARRAY],
	TYPE_PACKED_VECTOR3_ARRAY: [TYPE_ARRAY],
	TYPE_PACKED_COLOR_ARRAY: [TYPE_ARRAY],
	TYPE_PACKED_VECTOR4_ARRAY: [TYPE_ARRAY],
}


## Returns the inheritance tree of a class type reference or name.
## [br]The tree of a script without class_name starts at its first named ancestor, or at its
## native base class, even if [param include_self] is [code]false[/code].
static func get_inheritance_list(class_type: Variant, include_self: bool = false) -> Array[String]:
	var final_class_name: String

	if class_type is String:
		final_class_name = class_type

	elif class_type is Script or class_type is Object:
		final_class_name = get_type_name(class_type)

	# Script name > Base Script name > Base Native Class name. The script itself can't be listed
	# without a name, so the ancestor that get_type_name() returned is listed in its place.
	if class_type is Script and _get_script_global_name(class_type).is_empty():
		include_self = true

	var inheritance_list: Array[String]
	if include_self:
		inheritance_list.append(final_class_name)

	# Search custom script
	var keep_searching := true
	var parent_script := final_class_name

	while keep_searching:
		keep_searching = false

		for inner_script in ProjectSettings.get_global_class_list():
			if inner_script["class"] == parent_script:
				parent_script = inner_script["base"]
				inheritance_list.append(parent_script)
				keep_searching = true
				break

	# Search native node classes
	keep_searching = true

	while keep_searching:
		keep_searching = false
		parent_script = ClassDB.get_parent_class(parent_script)

		if not parent_script == "":
			inheritance_list.append(parent_script)
			keep_searching = true

	return inheritance_list


static func get_script_inheritance_list(
	script: Script,
	include_self: bool = false,
) -> Array[Script]:
	var result: Array[Script] = []
	var current: Script = script.get_base_script() if not include_self else script

	while current:
		result.append(current)
		current = current.get_base_script()

	return result


## Returns the full inheritance chain of [param script] as an array of strings.
## [br]Script ancestors are represented by their global class name, or by their
## [code]resource_path[/code] if no [code]class_name[/code] is declared.
## Native class ancestors are appended after the script chain.
## [br]If [param include_self] is [code]true[/code], [param script] itself is included first.
static func get_script_inheritance_list_strings(
	script: Script,
	include_self: bool = false,
) -> Array[String]:
	var inheritance_list_builtin := get_inheritance_list(script)
	var inheritance_script_list := get_script_inheritance_list(script, include_self)
	var inheritance_script_list_string: Array[String]
	for s: Script in inheritance_script_list:
		inheritance_script_list_string.append(
			str(s.get_global_name()) if s.get_global_name() else s.resource_path
		)

	return inheritance_script_list_string + inheritance_list_builtin


## Sorts an array of class identifiers so that parent classes always appear before child classes.
## [br]Each element can be a class name or builtin (e.g. [code]"Node"[/code])
## or a script path (e.g. [code]"res://my_class.gd"[/code]).
## [br]Returns a new sorted array. Elements that cannot be resolved are kept in place.
static func sort_by_inheritance(classes_names: Array[String]) -> Array[String]:
	var n := classes_names.size()
	if n <= 1:
		return classes_names.duplicate()

	# Returns all ancestor class names/paths for a given entry, with caching
	var cache := { }
	var ancestors_of := func(entry: String) -> Array:
		if entry not in cache:
			cache[entry] = (
				get_script_inheritance_list_strings(load(entry), false)
				if entry.begins_with("res://")
				else get_inheritance_list(entry, false)
			)
		return cache[entry]

	# Build graph: edge i→j means class[i] is ancestor of class[j] (must come before)
	var in_degree := PackedInt32Array()
	in_degree.resize(n)
	var adj: Array[Array] = []
	adj.resize(n)
	for i in n:
		adj[i] = []
		for j in n:
			if i != j and ancestors_of.call(classes_names[j]).has(classes_names[i]):
				adj[i].append(j)
				in_degree[j] += 1

	# Kahn's topological sort
	var queue: Array[int]
	var result: Array[String] = []
	queue.assign(
		range(n).filter(
			func(i: int) -> bool:
				return in_degree[i] == 0,
		)
	)
	while not queue.is_empty():
		var idx: int = queue.pop_front()
		result.append(classes_names[idx])
		for j: int in adj[idx]:
			in_degree[j] -= 1
			if in_degree[j] == 0:
				queue.append(j)

	return result


## Given that [param property_info] is a class descriptor from get_property_list(),
## returns the class name or the script path if no name declared.
static func get_class_name_or_path_from_prop(property_info: Dictionary) -> String:
	if not is_class_property(property_info):
		return ""

	var prop_name: String = property_info[&"name"]
	var hint_string: String = property_info[&"hint_string"]
	if not hint_string.begins_with("res://"):
		return prop_name

	var script := load(hint_string) as Script
	if not (script and script is Script):
		return prop_name

	var global_name := script.get_global_name()
	return str(global_name) if global_name else hint_string


## Returns [code]true[/code] if [param property_info] is a class descriptor entry
## from [method Object.get_property_list].
static func is_class_property(property_info: Dictionary) -> bool:
	return (
		property_info[&"name"] != "" and property_info[&"type"] == TYPE_NIL
		and property_info[&"usage"] & PROPERTY_USAGE_CATEGORY != 0
		and property_info[&"hint_string"] != ""
	)


## Returns the type name of any given type or it's instance.
## [br][br][param obj]: Accepts anything other than built-in Variant types directly.
## [br] This includes Native Classes, user-defined Scripts,
## instances of Node/Resource or any Variant value, including [code]null[/code].
## [br]A script without class_name gets the name of its first named ancestor, or of its native base
## class.
static func get_type_name(obj: Variant) -> String:
	var class_type_name: String

	if (obj is Node or obj is Resource) and obj.get_script():
		obj = obj.get_script()

	if obj is Script:
		class_type_name = _get_script_global_name(obj)

		if class_type_name.is_empty() and obj.get_base_script():
			# recursion until we get a global name or hit a built-in class
			class_type_name = get_type_name(obj.get_base_script())

		if class_type_name.is_empty():
			# Not get_class(), which is the class of the script object itself (GDScript).
			class_type_name = obj.get_instance_base_type()

	elif obj is Object and is_native(obj):
		# TODO: replace properly.
		#class_type_name = GDScriptUtilities.native_classes.get((obj as Object).get_instance_id(), "")
		return "GDScriptNativeClass"

	elif obj is Object:
		class_type_name = obj.get_class()

	elif typeof(obj) == TYPE_ARRAY:
		class_type_name = _get_typed_array_name(obj)

	elif typeof(obj) == TYPE_DICTIONARY:
		class_type_name = _get_typed_dictionary_name(obj)

	else:
		class_type_name = type_string(typeof(obj))

	return class_type_name


## Returns an [Object] that represents the type of a Native Class or user-defined Script.
## [br]It produces a result similar to [code]var class_type = Node as Object[/code].
static func get_type(classname: String) -> Object:
	var result: Object

	if is_script(classname):
		for inner_script in ProjectSettings.get_global_class_list():
			if inner_script["class"] == classname:
				result = load(inner_script["path"])
				break

	elif (
		ClassDB.class_exists(classname) and ClassDB.is_class_enabled(classname)
		#and not GDScriptUtilities.native_classes_invalid.has(classname)
	):
		result = get_type_unsafe(classname)

	return result


## Used by [method get_type] and core plugin features. Executes with minimal validation.
static func get_type_unsafe(classname: String) -> Object:
	var _script := GDScript.new()
	if Engine.is_editor_hint():
		_script.set_source_code(_SCRIPT_BODY_EDITOR % [classname, classname])
	else:
		_script.set_source_code(_SCRIPT_BODY_RUNTIME % [classname])

	var error := _script.reload()
	var result: Object

	if error == OK:
		result = _script.eval()

	return result


## Checks if [param class_type] is the same or inherits from [param base_class_type].
## [br]Similar to [method Object.is_class], but searches the entire inheritance,
## including Native Classes and user-created Scripts.
## [br][br]Both parameters accept String names, instances and types of Scripts or Native Classes.
static func is_class_of(class_type: Variant, base_class_type: Variant) -> bool:
	var class_type_name: String
	if class_type is String or class_type is StringName:
		class_type_name = class_type
	elif class_type is Object:
		class_type_name = get_type_name(class_type)
	else:
		return false

	var base_class_type_name := ""
	if base_class_type is String or base_class_type is StringName:
		base_class_type_name = base_class_type
	elif base_class_type is Object:
		base_class_type_name = get_type_name(base_class_type)
	else:
		return false

	if not is_valid(class_type_name) or not is_valid(base_class_type_name):
		return false

	var inheritance_list := get_inheritance_list(class_type_name, true)
	return inheritance_list.has(base_class_type_name)


## Checks if [param class_type] is a reference or name that represents a valid Native Class.
static func is_native(class_type: Variant) -> bool:
	if not class_type:
		return false

	if class_type is String or class_type is StringName:
		return ClassDB.class_exists(class_type) and ClassDB.is_class_enabled(class_type)
	elif class_type is Object and (class_type as Object).get_class() == "GDScriptNativeClass":
		return true
	else:
		return false


## Checks if a [param class_type] is a reference or name that matches an existing user-defined Script.
## Similar to [code]is GDScript[/code], but also accepts string names.
static func is_script(script: Variant) -> bool:
	var script_name: String

	if script is Script:
		return true

	elif script is String:
		script_name = script

	if not script or script_name.is_empty():
		return false

	var result := false
	for inner_script in ProjectSettings.get_global_class_list():
		if inner_script["class"] == script_name:
			result = true
			break

	return result


# WARNING: hacky
## Returns an array of property names declared in a Native Class or user-defined Script, based on a reference or name.
## [br][br][param obj]: Accepts anything other than built-in Variant types directly.
## [br] This includes Native Classes, user-defined Scripts, instances of Node/Resource.
static func get_class_property_names(class_type: Variant) -> Array[String]:
	var prop_names: Array[String] = []
	if not class_type:
		return prop_names

	if is_native(class_type):
		var classname: String = class_type if class_type is String else get_type_name(class_type)
		var props_native := ClassDB.class_get_property_list(classname)
		for p in props_native:
			if not p.name.is_empty() and not p.type == TYPE_NIL:
				prop_names.append(p.name)

	elif is_script(class_type):
		var obj: Script = class_type if class_type is Script else get_type(class_type)
		if obj is Script:
			var script := obj as Script
			var script_props := script.get_script_property_list()
			for p in script_props:
				if not p.name.is_empty() and not p.type == TYPE_NIL:
					prop_names.append(p.name)

		var props := obj.get_property_list()
		for p in props:
			if not p.name.is_empty() and not p.type == TYPE_NIL:
				prop_names.append(p.name)

	return prop_names


## Checks if a given type ID represents any built-in type except TYPE_OBJECT.
## Can receive other type IDs to exclude.
static func is_type_builtin(type_id: Variant.Type, exclusions: Array[int] = []) -> bool:
	if type_id == TYPE_OBJECT:
		return false

	return not exclusions.has(type_id)


## Checks if a string represents an existing Native Class or user-defined Script
static func is_valid(classname: String) -> bool:
	return is_script(classname) or is_native(classname)


## Returns the class_name declared by [param script] itself, or an empty string.
static func _get_script_global_name(script: Script) -> String:
	if Compat.is_engine_version_equal_or_newer(4, 3):
		return script.get_global_name()

	for global_class: Dictionary in ProjectSettings.get_global_class_list():
		if global_class["path"] == script.resource_path:
			return global_class["class"]
	return ""


static func _get_typed_array_name(value: Array) -> String:
	var array_name := type_string(typeof(value))

	# Not a typed Array
	if not value.is_typed():
		return array_name

	var typed_array_name := ""
	if is_type_builtin(value.get_typed_builtin()):
		typed_array_name = type_string(value.get_typed_builtin())
	elif value.get_typed_script() != null:
		typed_array_name = get_type_name(value.get_typed_script())
	else:
		typed_array_name = value.get_typed_class_name()

	return "%s[%s]" % [array_name, typed_array_name]


static func _get_typed_dictionary_name(value: Dictionary) -> String:
	var dictionary_name := type_string(typeof(value))

	if Compat.is_engine_version_older(4, 4):
		return dictionary_name

	# Not a typed Dictionary
	if not value.is_typed():
		return dictionary_name

	# Key
	var dictionary_key_type_name := ""
	if not value.is_typed_key():
		dictionary_key_type_name = "any"
	elif is_type_builtin(value.get_typed_key_builtin()):
		dictionary_key_type_name = type_string(value.get_typed_key_builtin())
	elif value.get_typed_key_script() != null:
		dictionary_key_type_name = get_type_name(value.get_typed_key_script())
	else:
		dictionary_key_type_name = value.get_typed_key_class_name()

	# Value
	var dictionary_value_type_name := ""
	if not value.is_typed_value():
		dictionary_value_type_name = "any"
	elif is_type_builtin(value.get_typed_value_builtin()):
		dictionary_value_type_name = type_string(value.get_typed_value_builtin())
	elif value.get_typed_value_script() != null:
		dictionary_value_type_name = get_type_name(value.get_typed_value_script())
	else:
		dictionary_value_type_name = value.get_typed_value_class_name()

	return "%s[%s,%s]" % [dictionary_name, dictionary_key_type_name, dictionary_value_type_name]


## Returns all declared types of a property as an array of strings (e.g. ["int"], ["Array[int]"],
## ["BaseMaterial3D","ShaderMaterial"], ...). Typed collections are named as by [method get_type_name].
static func get_property_declared_types(target: Variant, property_name: String) -> Array[String]:
	var types: Array[String] = []
	var target_obj: Object = null
	if target is String:
		target_obj = get_type(target)
	elif target is Object:
		target_obj = target
	else:
		return types
	if not target_obj or not target_obj.has_method("get_property_list"):
		return types
	for p: Dictionary in target_obj.get_property_list():
		if p["name"] == property_name:
			types.append_array(get_declared_types(p["type"], p["hint"], p["hint_string"]))
	return types


## Same as [method get_property_declared_types], for a property that has this type and this hint.
static func get_declared_types(
	type: Variant.Type,
	hint: PropertyHint,
	hint_string: String,
) -> Array[String]:
	if type == TYPE_OBJECT and hint_string:
		var types: Array[String] = []
		for class_str in hint_string.split(","):
			types.append(class_str.strip_edges())
		return types
	if hint in _COLLECTION_HINTS and hint_string:
		if type == TYPE_ARRAY:
			return ["Array[%s]" % _get_element_type_name(hint_string)]
		if type == TYPE_DICTIONARY and ";" in hint_string:
			var hints := hint_string.split(";", true, 1)
			return [
				"Dictionary[%s,%s]"
				% [_get_element_type_name(hints[0]), _get_element_type_name(hints[1])],
			]
	return [type_string(type)]


# The type of the elements in the hint of an array, or of the keys or values of a dictionary: "2:"
# gives "int", "4/13:*.png" gives "String" and "24/17:Texture2D" gives "Texture2D".
static func _get_element_type_name(hint_string: String) -> String:
	var type_id := hint_string.get_slice(":", 0).get_slice("/", 0)
	if not type_id.is_valid_int():
		return hint_string # Native classes may give the name itself.
	match type_id.to_int():
		TYPE_NIL:
			return "any"
		TYPE_OBJECT:
			return hint_string.get_slice(":", 1)
	return type_string(type_id.to_int())


## Converts [param value] to one of [param declared_types] (see [method get_property_declared_types])
## when an implicit conversion is supported: any value but [code]null[/code] to String, or one listed
## in [constant _IMPLICIT_CONVERSIONS]. Unlike [method @GlobalScope.type_convert], returns
## [param value] unchanged when no conversion applies, so that [method is_assignable] rejects it.
static func convert_implicitly(value: Variant, declared_types: Array[String]) -> Variant:
	if value != null and type_string(TYPE_STRING) in declared_types:
		return str(value)
	for target_type: Variant.Type in _IMPLICIT_CONVERSIONS.get(typeof(value), []):
		if type_string(target_type) in declared_types:
			return type_convert(value, target_type)
	return value


## True if [param value] can be assigned to a property declared with one of [param declared_types]
## (see [method get_property_declared_types]). [code]null[/code] is assignable to any class type.
## The elements of an array or a dictionary must have the declared types too.
static func is_assignable(value: Variant, declared_types: Array[String]) -> bool:
	# is_class_of() also reads the name and the script of a class, which aren't instances of it.
	var is_instance := value is Object and value is not Script
	for declared_type: String in declared_types:
		if (
			(is_type_builtin(typeof(value)) and type_string(typeof(value)) == declared_type)
			or (value is Object and value.is_class(declared_type))
			or (is_instance and is_class_of(value, declared_type))
			or (value == null and is_valid(declared_type))
			or _is_typed_collection_assignable(value, declared_type)
		):
			return true
	return false


# The elements of an untyped collection decide, as its type may only be in the hint of its property:
# a C# array exports as an untyped Array.
static func _is_typed_collection_assignable(value: Variant, declared_type: String) -> bool:
	if value is not Array and value is not Dictionary:
		return false
	if value.is_typed():
		return get_type_name(value) == declared_type
	var element_types := declared_type.get_slice("[", 1).trim_suffix("]").split(",")
	if value is Array:
		return declared_type.begins_with("Array[") and _are_assignable(value, element_types[0])
	return (
		declared_type.begins_with("Dictionary[") and _are_assignable(value.keys(), element_types[0])
		and _are_assignable(value.values(), element_types[1])
	)


static func _are_assignable(values: Array, declared_type: String) -> bool:
	if declared_type == "any":
		return true
	var declared_types: Array[String] = [declared_type]
	return values.all(
		func(value: Variant) -> bool:
			return is_assignable(value, declared_types),
	)


## Returns [param value] with the types of the elements of [param typed_value], if it is an array or
## a dictionary that can have them. A script ignores an untyped array set to a typed property.
static func convert_collection(value: Variant, typed_value: Variant) -> Variant:
	if not _is_typed_collection_assignable(value, get_type_name(typed_value)):
		return value
	if value is Array:
		return Array(
			value,
			typed_value.get_typed_builtin(),
			typed_value.get_typed_class_name(),
			typed_value.get_typed_script(),
		)
	return Dictionary(
		value,
		typed_value.get_typed_key_builtin(),
		typed_value.get_typed_key_class_name(),
		typed_value.get_typed_key_script(),
		typed_value.get_typed_value_builtin(),
		typed_value.get_typed_value_class_name(),
		typed_value.get_typed_value_script(),
	)


## Returns the value that the revert button of the inspector gives to a property of
## [param object], or [code]null[/code] if it has none.
static func get_default_value(object: Object, property: StringName) -> Variant:
	if object.property_can_revert(property):
		return object.property_get_revert(property)
	var script: Script = object.get_script()
	var value: Variant = script.get_property_default_value(property) if script else null
	if value == null: # A script only knows the properties that it declares.
		value = ClassDB.class_get_property_default_value(object.get_class(), property)
	return value


## Returns a copy of [param value] that only shares the resources saved in a file of their own.
## [method Array.duplicate] would also share the built-in ones that it holds. [param copies] has
## the built-in resources already copied, as they may hold each other.
static func duplicate_value(
	value: Variant,
	copies: Dictionary[Resource, Resource] = { },
) -> Variant:
	if value is Resource:
		return _duplicate_built_in_resource(value, copies)
	if value is Array:
		var array := (value as Array).duplicate()
		for idx in array.size():
			array[idx] = duplicate_value(array[idx], copies)
		return array
	if value is Dictionary:
		var original: Dictionary = value
		var dictionary := original.duplicate() # Keeps the types of the keys and values.
		dictionary.clear()
		for key: Variant in original:
			dictionary[duplicate_value(key, copies)] = duplicate_value(original[key], copies)
		return dictionary
	if typeof(value) >= TYPE_PACKED_BYTE_ARRAY: # The last types are the packed arrays.
		return value.duplicate()
	return value


static func _duplicate_built_in_resource(
	resource: Resource,
	copies: Dictionary[Resource, Resource],
) -> Resource:
	if not resource.is_built_in() or resource is Script:
		return resource
	if not copies.has(resource):
		var copy := resource.duplicate()
		copies[resource] = copy
		for property: Dictionary in resource.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE:
				copy.set(property.name, duplicate_value(resource.get(property.name), copies))
	return copies[resource]


## Returns the default (zero/empty) value for a given built-in Variant type.
static func get_type_builtin_default_value(type_id: Variant.Type) -> Variant:
	match type_id:
		TYPE_AABB:
			return AABB()
		TYPE_ARRAY:
			return Array()
		TYPE_BASIS:
			return Basis()
		TYPE_BOOL:
			return bool() # false
		TYPE_CALLABLE:
			return Callable()
		TYPE_COLOR:
			return Color() # black
		TYPE_DICTIONARY:
			return Dictionary()
		TYPE_FLOAT:
			return float()
		TYPE_INT:
			return int()
		TYPE_NIL:
			return null
		TYPE_NODE_PATH:
			return NodePath()
		TYPE_OBJECT:
			return Object.new()
		TYPE_PACKED_BYTE_ARRAY:
			return PackedByteArray()
		TYPE_PACKED_COLOR_ARRAY:
			return PackedColorArray()
		TYPE_PACKED_FLOAT32_ARRAY:
			return PackedFloat32Array()
		TYPE_PACKED_FLOAT64_ARRAY:
			return PackedFloat64Array()
		TYPE_PACKED_INT32_ARRAY:
			return PackedInt32Array()
		TYPE_PACKED_INT64_ARRAY:
			return PackedInt64Array()
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray()
		TYPE_PACKED_VECTOR2_ARRAY:
			return PackedVector2Array()
		TYPE_PACKED_VECTOR3_ARRAY:
			return PackedVector3Array()
		TYPE_PACKED_VECTOR4_ARRAY:
			return PackedVector4Array()
		TYPE_PLANE:
			return Plane()
		TYPE_PROJECTION:
			return Projection()
		TYPE_QUATERNION:
			return Quaternion()
		TYPE_RECT2:
			return Rect2()
		TYPE_RECT2I:
			return Rect2i()
		TYPE_RID:
			return RID()
		TYPE_SIGNAL:
			return Signal()
		TYPE_STRING:
			return String()
		TYPE_STRING_NAME:
			return StringName()
		TYPE_TRANSFORM2D:
			return Transform2D()
		TYPE_TRANSFORM3D:
			return Transform3D()
		TYPE_VECTOR2:
			return Vector2()
		TYPE_VECTOR2I:
			return Vector2i()
		TYPE_VECTOR3:
			return Vector3()
		TYPE_VECTOR3I:
			return Vector3i()
		TYPE_VECTOR4:
			return Vector4()
		TYPE_VECTOR4I:
			return Vector4i()
		_:
			return null
