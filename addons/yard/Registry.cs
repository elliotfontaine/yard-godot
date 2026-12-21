// SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
// SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
//
// SPDX-License-Identifier: MIT

using System;
using Godot;
using Godot.Collections;

namespace YARD;


/// <summary>
/// Members of <see cref="Registry{TResource}"/> that don't depend on its resource type.
/// </summary>
public static class Registry
{
	/// <summary>
	/// Constant to be used with <see cref="ExportAttribute"/> instead of a <see cref="PropertyHint"/> value.
	/// <para>Enables a dropdown in the inspector and the YARD table for any <see cref="StringName"/> or
	/// <c>string</c> property, populated with the string IDs of a registry. Also works on the elements of a
	/// <c>string[]</c>.</para>
	/// <para><b>Note:</b> Typed <see cref="Array{T}"/> and <see cref="Dictionary{TKey, TValue}"/> exports
	/// ignore this hint, as Godot replaces it with the hint of their element types. Use
	/// <see cref="ApplyHint"/> for them.</para>
	/// <para>The hint string accepts up to two comma-separated values:</para>
	/// <list type="bullet">
	///   <item><description><b>registry</b> (required): <c>res://</c> or <c>uid://</c> path to the registry.</description></item>
	///   <item><description><b>suggestion</b> (optional, default <c>false</c>): only suggests the string IDs, like
	///   <see cref="PropertyHint.EnumSuggestion"/>. Adds an empty option and allows typing any value.</description></item>
	/// </list>
	/// <para>Named options can follow them:</para>
	/// <list type="bullet">
	///   <item><description><c>sort=property</c>: orders the dropdown by an indexed property instead of registry order.
	///   Prefix the property with <c>-</c> for descending order. Entries without a value for that property come last.</description></item>
	/// </list>
	/// <code>
	/// private const string ItemRegistry = "res://data/registries/item_registry.tres";
	///
	/// [Export(Registry.PropertyHintCustom, ItemRegistry)]
	/// public StringName Item { get; set; }
	///
	/// [Export(Registry.PropertyHintCustom, ItemRegistry + ",true")]
	/// public StringName ItemOrCustom { get; set; }
	///
	/// [Export(Registry.PropertyHintCustom, ItemRegistry + ",sort=-price")]
	/// public StringName PriciestFirst { get; set; }
	///
	/// [Export(Registry.PropertyHintCustom, ItemRegistry)]
	/// public string[] Loot { get; set; }
	/// </code>
	/// </summary>
	public const PropertyHint PropertyHintCustom = (PropertyHint)1024; // Same value as PROPERTY_HINT_CUSTOM in registry.gd.

	/// <summary>
	/// Gives <paramref name="property"/> the <see cref="PropertyHintCustom"/> hint if it is the one named
	/// <paramref name="propertyName"/>. Call it from <see cref="GodotObject._ValidateProperty"/>.
	/// <para>Use it for typed <see cref="Array{T}"/> and <see cref="Dictionary{TKey, TValue}"/> exports,
	/// whose hint set in <see cref="ExportAttribute"/> is replaced by Godot. The class must have the
	/// <see cref="ToolAttribute"/>, as the editor doesn't run the code of other scripts, and the
	/// collection must not be <c>null</c>.</para>
	/// <code>
	/// [Tool]
	/// [GlobalClass]
	/// public partial class Shop : Resource
	/// {
	///     private const string ItemRegistry = "res://data/registries/item_registry.tres";
	///
	///     [Export]
	///     public Array&lt;StringName&gt; Loot { get; set; } = new();
	///
	///     [Export]
	///     public Dictionary&lt;StringName, int&gt; Prices { get; set; } = new();
	///
	///     public override void _ValidateProperty(Dictionary property)
	///     {
	///         Registry.ApplyHint(property, nameof(Loot), ItemRegistry);
	///         Registry.ApplyHint(property, nameof(Prices), ItemRegistry);
	///     }
	/// }
	/// </code>
	/// </summary>
	/// <param name="property">Property dictionary received by <see cref="GodotObject._ValidateProperty"/>.</param>
	/// <param name="propertyName">Name of the property to give the hint to.</param>
	/// <param name="hintString">Hint string, in the format described in <see cref="PropertyHintCustom"/>.</param>
	/// <returns><c>true</c> if <paramref name="property"/> is the one named <paramref name="propertyName"/>.</returns>
	public static bool ApplyHint(Dictionary property, string propertyName, string hintString)
	{
		if (property["name"].AsString() != propertyName)
		{
			return false;
		}
		property["hint"] = (int)PropertyHintCustom;
		property["hint_string"] = hintString;
		return true;
	}
}


/// <summary>
/// Container for resource references, identified by string IDs.
/// <para>A registry maps string IDs (such as <c>"skeleton"</c>) to resource UIDs. It doesn't load
/// the resources itself: they are loaded on demand with <see cref="LoadEntry"/> or the
/// <c>LoadAll*</c> methods. Properties of the resources can be indexed in the editor, to query
/// entries with <see cref="Filter"/> and <see cref="Where"/> without loading them.</para>
/// <para>Entries are added and edited in the YARD tab of the editor. A registry isn't meant to be
/// modified at runtime.</para>
/// <code>
/// private readonly Registry&lt;Enemy&gt; _enemies = new("res://data/enemy_registry.tres");
///
/// public override void _Ready()
/// {
///     // Load a single entry.
///     Enemy skeleton = _enemies.LoadEntry("skeleton");
///
///     // Query indexed properties. Returns string IDs, nothing is loaded.
///     var bossIds = _enemies.Filter("is_boss", true);
///     var eliteIds = _enemies.Where(new Dictionary&lt;StringName, Variant&gt;
///     {
///         { "weapon.rarity", (int)Rarity.Epic }, // Dot notation for subresources.
///         { "level", Callable.From((int level) =&gt; level &gt;= 10) },
///     });
///
///     // Load only the matching entries.
///     foreach (StringName id in eliteIds)
///     {
///         Enemy elite = _enemies.LoadEntry(id);
///     }
/// }
/// </code>
/// <para>See also:</para>
/// <list type="bullet">
///   <item><description><see cref="Godot.Resource"/> - Base class for serializable objects.</description></item>
///   <item><description><see cref="Godot.ResourceLoader"/> - A singleton for loading resource files.</description></item>
/// </list>
/// </summary>
/// <typeparam name="TResource">The type of Resource contained in the Registry.</typeparam>
public class Registry<[MustBeVariant] TResource> where TResource : Resource
{
	private readonly Resource _registry;

	/// <summary>
	/// Constructs a Registry wrapper from a resource path.
	/// Loads the Registry resource at the given path.
	/// </summary>
	/// <param name="path">Path to the Registry resource.</param>
	public Registry(string path)
	{
		_registry = ResourceLoader.Load<Resource>(path);
		if (_registry == null)
		{
			GD.PushError($"Registry not found: {path}");
		}
	}

	/// <summary>
	/// Constructs a Registry wrapper from an existing Registry resource instance.
	/// </summary>
	/// <param name="registry">Registry resource instance.</param>
	public Registry(Resource registry)
	{
		_registry = registry;
	}

	// -----------------------------
	// Lookup
	// -----------------------------

	/// <summary>
	/// Returns true if the given id exists in the registry.
	/// The id may be either a string ID (e.g. "enemy_skeleton") or a UID (e.g. "uid://dqtv77mng5dyh").
	/// </summary>
	/// <param name="id">String ID or UID to check.</param>
	public bool Has(StringName id) => _registry.Call("has", id).AsBool();

	/// <summary>
	/// Returns true if the given string ID is present in the registry.
	/// </summary>
	/// <param name="id">String ID to check.</param>
	public bool HasStringId(StringName id) => _registry.Call("has_string_id", id).AsBool();

	/// <summary>
	/// Returns true if the given UID is present in the registry.
	/// The UID must start with "uid://".
	/// </summary>
	/// <param name="id">UID to check.</param>
	public bool HasUid(StringName id) => _registry.Call("has_uid", id).AsBool();

	/// <summary>
	/// Resolves any identifier (string ID or UID) to its UID form.
	/// If id is already a registered UID, it is returned unchanged.
	/// If id is a registered string ID, returns the corresponding UID.
	/// Returns an empty StringName when id cannot be resolved.
	/// </summary>
	/// <param name="id">String ID or UID to resolve.</param>
	public StringName GetUid(StringName id) => _registry.Call("get_uid", id).AsStringName();

	/// <summary>
	/// Resolves any identifier (string ID or UID) to its string ID form.
	/// If id is already a registered string ID, it is returned unchanged.
	/// If id is a registered UID, returns the corresponding string ID.
	/// Returns an empty StringName when id cannot be resolved.
	/// </summary>
	/// <param name="id">String ID or UID to resolve.</param>
	public StringName GetStringId(StringName id) => _registry.Call("get_string_id", id).AsStringName();

	/// <summary>
	/// Returns the string ID of a loaded <see cref="Resource"/>.
	/// Returns an empty <c>StringName</c> if the resource is null, has no file path,
	/// or is not present in the registry.
	/// <para><b>Warning:</b> This will not work with resources duplicated via
	/// <see cref="Resource.Duplicate"/>, as duplicated resources have an empty
	/// <see cref="Resource.ResourcePath"/>.</para>
	/// </summary>
	/// <param name="res">Resource instance to look up.</param>
	public StringName GetStringIdOf(Resource res) => _registry.Call("get_string_id_of", res).AsStringName();

	/// <summary>
	/// Returns an Array of all registered string IDs.
	/// </summary>
	public Array<StringName> GetAllStringIds() => (Array<StringName>) _registry.Call("get_all_string_ids");

	/// <summary>
	/// Returns an Array of all registered UIDs.
	/// Each entry is a StringName in the form "uid://...".
	/// </summary>
	public Array<StringName> GetAllUids() => (Array<StringName>) _registry.Call("get_all_uids");

	/// <summary>
	/// Returns an Array of all property names that have been baked into the property index.
	/// <para>Each entry in the returned array is a <c>StringName</c> corresponding to a property key
	/// that can be queried using <see cref="Filter"/> or <see cref="Where"/>.</para>
	/// <para>Use this method to inspect which properties are available for fast lookup at runtime, without loading the underlying resources.</para>
	/// </summary>
	public Array<StringName> GetIndexedProperties() => (Array<StringName>) _registry.Call("get_indexed_properties");

	/// <summary>
	/// Returns the number of entries in the registry. Empty registries always return 0.
	/// See also IsEmpty.
	/// </summary>
	public int Size() => (int) _registry.Call("size");

	/// <summary>
	/// Returns true if the registry contains no entries.
	/// See also Size.
	/// </summary>
	public bool IsEmpty() => _registry.Call("is_empty").AsBool();

	// -----------------------------
	// Loading
	// -----------------------------

	/// <summary>
	/// Loads the resource associated with id (string ID or UID) and returns it.
	/// Returns null if the entry does not exist or cannot be loaded.
	/// typeHint and cacheMode are passed down to ResourceLoader.Load.
	/// </summary>
	/// <param name="id">String ID or UID to load.</param>
	/// <param name="typeHint">Optional type hint for ResourceLoader.</param>
	/// <param name="cacheMode">ResourceLoader cache mode.</param>
	public TResource LoadEntry(StringName id, string typeHint = "", ResourceLoader.CacheMode cacheMode = ResourceLoader.CacheMode.Reuse)
	{
		return _registry.Call("load_entry", id, typeHint, (int)cacheMode).As<TResource>();
	}

	/// <summary>
	/// Loads all registered resources in a blocking manner.
	/// <para>Returns a dictionary mapping string IDs to their loaded <c>Resource</c> instances.</para>
	/// <para>Missing or invalid entries are skipped.</para>
	/// <para><paramref name="typeHint"/> and <paramref name="cacheMode"/> are passed down to <see cref="ResourceLoader.Load"/>.</para>
	/// </summary>
	/// <param name="typeHint">Optional type hint for ResourceLoader.</param>
	/// <param name="cacheMode">ResourceLoader cache mode.</param>
	public Dictionary<StringName, TResource> LoadAllBlocking(string typeHint = "", ResourceLoader.CacheMode cacheMode = ResourceLoader.CacheMode.Reuse)
	{
		var rawDict = (Dictionary)_registry.Call("load_all_blocking", typeHint, (int)cacheMode);
		return new Dictionary<StringName, TResource>(rawDict);
	}

	/// <summary>
	/// Requests threaded loading for all entries and returns a <see cref="RegistryLoadTracker"/>.
	/// <para>The returned tracker can be used to monitor progress, inspect statuses,
	/// and retrieve loaded resources as they become available.</para>
	/// <para><paramref name="typeHint"/>, <paramref name="useSubThreads"/> and <paramref name="cacheMode"/>
	/// are passed down to <see cref="ResourceLoader.LoadThreadedRequest"/>: see its description for details.</para>
	/// </summary>
	/// <param name="typeHint">Optional type hint for ResourceLoader.</param>
	/// <param name="useSubThreads">Whether to use sub-threads for loading.</param>
	/// <param name="cacheMode">ResourceLoader cache mode.</param>
	public RegistryLoadTracker LoadAllThreadedRequest(string typeHint = "", bool useSubThreads = false, ResourceLoader.CacheMode cacheMode = ResourceLoader.CacheMode.Reuse)
	{
		var tracker = (GodotObject) _registry.Call("load_all_threaded_request", typeHint, useSubThreads, (int)cacheMode);
		return new RegistryLoadTracker(tracker);
	}

	// -----------------------------
	// Filtering
	// -----------------------------

	/// <summary>
	/// Returns the string IDs of all entries whose property matches <paramref name="criterion"/>.
	/// <para>Criterion is either an exact value <see cref="Variant"/> or a <see cref="Callable"/> predicate
	/// receiving the property value and returning a <see cref="bool"/>.</para>
	/// <para>Requires the property index to have been baked for <paramref name="property"/>.</para>
	/// <para>Returns an empty array if the property is not indexed or no entry matches.</para>
	/// </summary>
	/// <param name="property">Property name to filter by.</param>
	/// <param name="criterion">Exact value to match, or predicate receiving the property value.</param>
	public Array<StringName> Filter(StringName property, Variant criterion) => (Array<StringName>) _registry.Call("filter", property, criterion);

	/// <summary>
	/// Returns the string IDs of all entries whose property equals <paramref name="value"/>.
	/// <para>Requires the property index to have been baked for <paramref name="property"/>.</para>
	/// <para>Returns an empty array if the property is not indexed or no entry has that value.</para>
	/// DEPRECATED: This method is outdated. Use <see cref="Filter"/> instead.
	/// </summary>
	/// <param name="property">Property name to filter by.</param>
	/// <param name="value">Value to match.</param>
	[Obsolete("Please use Filter instead.")]
	public Array<StringName> FilterByValue(StringName property, Variant value) => (Array<StringName>) _registry.Call("filter_by_value", property, value);

	/// <summary>
	/// Returns the string IDs of all entries whose property satisfies <paramref name="predicate"/>.
	/// <para>Predicate receives the property value and must return a bool.</para>
	/// <para>Requires the property index to have been baked for <paramref name="property"/>.</para>
	/// <para>Returns an empty array if the property is not indexed or no value matches the predicate.</para>
	/// DEPRECATED: This method is outdated. Use <see cref="Filter"/> instead.
	/// </summary>
	/// <param name="property">Property name to filter by.</param>
	/// <param name="predicate">Predicate to apply to property values.</param>
	[Obsolete("Please use Filter instead.")]
	public Array<StringName> FilterBy(StringName property, Callable predicate) => (Array<StringName>) _registry.Call("filter_by", property, predicate);

	/// <summary>
	/// Returns the string IDs of all entries matching all criteria (AND logic).
	/// <para><paramref name="criteria"/> is a <c>Dictionary</c> mapping property names to their expected values.</para>
	/// <para>Requires the property index to have been baked for each property.</para>
	/// <para>Returns an empty array if any property is not indexed or if the intersection yields no results.</para>
	/// DEPRECATED: This method is outdated. Use <see cref="Where"/> instead.
	/// </summary>
	/// <param name="criteria">Dictionary of property names and expected values.</param>
	[Obsolete("Please use Where instead.")]
	public Array<StringName> FilterByValues(Dictionary<StringName, Variant> criteria) => (Array<StringName>) _registry.Call("filter_by_values", criteria);

	/// <summary>
	/// Returns true if <paramref name="property"/> has been baked into the property index.
	/// <para>Use this to guard calls to <see cref="Filter"/> and <see cref="Where"/>
	/// when indexing of a given property is not guaranteed.</para>
	/// </summary>
	/// <param name="property">Property name to check.</param>
	public bool IsPropertyIndexed(StringName property) => _registry.Call("is_property_indexed", property).AsBool();

	/// <summary>
	/// <para>Returns the string IDs of all entries matching all <paramref name="criteria"/> (AND logic).
	/// Each value in <paramref name="criteria"/> is either an exact <see cref="Variant"/> to match against, or a
	/// <see cref="Callable"/> predicate receiving the property value and returning a <see cref="bool"/>.</para>
	/// <para>Requires the property index to have been baked for each property.</para>
	/// <para>Returns an empty array if any property is not indexed or the intersection is empty.</para>
	/// </summary>
	/// <param name="criteria">Property names mapped to an exact value to match, or to a predicate
	/// receiving the property value.</param>
	public Array<StringName> Where(Dictionary<StringName, Variant> criteria) => (Array<StringName>) _registry.Call("where", criteria);

	// -----------------------------
	// Wrapper for RegistryLoadTracker
	// -----------------------------

	/// <summary>
	/// Loading tracker used with <see cref="LoadAllThreadedRequest"/>.
	/// <para>Returned by <see cref="LoadAllThreadedRequest"/>.
	/// Provides information about asynchronous resource loading.</para>
	/// <para><see cref="Requested"/>, <see cref="Status"/> and <see cref="GetLoadedResources"/> return
	/// dictionaries with one key per registry entry: its string ID. For example,
	/// <c>tracker.Status["skeleton"]</c> is the loading status of the <c>"skeleton"</c> entry.</para>
	/// <code>
	/// var tracker = _enemies.LoadAllThreadedRequest();
	///
	/// // Later, for example in _Process():
	/// if (tracker.Status["skeleton"] == ResourceLoader.ThreadLoadStatus.Loaded)
	/// {
	///     Enemy skeleton = tracker.GetLoadedResources()["skeleton"];
	/// }
	/// </code>
	/// </summary>
	public class RegistryLoadTracker
	{
		private readonly GodotObject _tracker;

		/// <summary>
		/// Wraps a tracker returned by the GDScript <c>Registry</c>.
		/// Use <see cref="LoadAllThreadedRequest"/> to get one.
		/// </summary>
		/// <param name="tracker">GDScript <c>RegistryLoadTracker</c> instance.</param>
		public RegistryLoadTracker(GodotObject tracker)
		{
			_tracker = tracker;
		}

		/// <summary>
		/// Overall load progress, from 0.0 to 1.0.
		/// Updates the loading states before returning.
		/// </summary>
		public float Progress => (float)_tracker.Get("progress");

		/// <summary>
		/// Returns the loaded resource of each entry as it becomes ready, <c>null</c> until then.
		/// Updates the loading states before returning.
		/// </summary>
		public Dictionary<StringName, TResource> GetLoadedResources()
		{
			var rawResources = (Dictionary)_tracker.Get("resources");
			return new Dictionary<StringName, TResource>(rawResources);
		}

		/// <summary>
		/// Tells, for each entry, if it was successfully requested through
		/// <see cref="ResourceLoader.LoadThreadedRequest"/>.
		/// </summary>
		public Dictionary<StringName, bool> Requested => (Dictionary<StringName, bool>) _tracker.Get("requested");

		/// <summary>
		/// Matches each entry string ID to its current <see cref="ResourceLoader.ThreadLoadStatus"/>.
		/// Updates the loading states before returning.
		/// </summary>
		public Dictionary<StringName, ResourceLoader.ThreadLoadStatus> Status => (Dictionary<StringName, ResourceLoader.ThreadLoadStatus>)_tracker.Get("status");
	}
}
