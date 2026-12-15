## WP-A.2c: how a character looks, separate from what it wears for stats (Inventory). Renderer-agnostic:
## every value is an id. Per look slot: a fashion look (transmog) that overrides the gear's look, a hidden flag,
## and dye per channel (palette ids). Appearance keys (hair, skin, eyes, tattoos, sak yant). Up to max_outfits
## saved outfits holding gear item ids plus all of the above; apply_outfit() equips through the Inventory.
## Rules: data/defs/rules/wardrobe_rules.json (wardrobe@1). Deterministic; load is atomic.
class_name Wardrobe
extends RefCounted

signal changed(kind: StringName, key: StringName)   # kind: fashion, hidden, dye, appearance, outfit

var slots: Array[StringName] = []
var channels: Array[StringName] = []
var palette := {}            # palette id -> "#hex"
var options := {}            # appearance key -> Array of ids
var max_outfits := 0
var name_max := 0
var _looks := {}             # allowed look ids (tiers) -> true
var _fashion := {}           # slot -> look
var _hidden := {}            # slot -> true
var _dye := {}               # slot -> {channel: palette id}
var _appearance := {}        # key -> id
var _outfits: Array = []     # index -> {} or {"name", "gear", "fashion", "hidden", "dye", "appearance"}

## rules: wardrobe@1 row; looks: the look ids pieces may show (e.g. warrior_10 … warrior_100). Once only.
func setup(rules: Variant, looks: Array) -> bool:
	if not slots.is_empty() or not rules_valid(rules) or looks.is_empty(): return false
	for l in looks:
		if not (l is String or l is StringName) or String(l).is_empty(): return false
	for s in rules.slots: slots.append(StringName(s))
	for c in rules.dye_channels: channels.append(StringName(c))
	palette = rules.palette.duplicate()
	for key in rules.appearance: options[StringName(key)] = rules.appearance[key].duplicate()
	max_outfits = int(rules.max_outfits)
	name_max = int(rules.outfit_name_max)
	for l in looks: _looks[StringName(l)] = true
	for key in options: _appearance[key] = StringName(options[key][0])
	_outfits.resize(max_outfits)
	for i in max_outfits: _outfits[i] = {}
	return true

static func rules_valid(r: Variant) -> bool:
	if not r is Dictionary or r.get("schema") != "wardrobe@1": return false
	for key in ["slots", "dye_channels"]:
		var list: Variant = r.get(key)
		if not list is Array or list.is_empty(): return false
		var seen := {}
		for v in list:
			if not v is String or v.is_empty() or seen.has(v): return false
			seen[v] = true
	if not r.get("palette") is Dictionary or r.palette.is_empty(): return false
	for id in r.palette:
		var hex: Variant = r.palette[id]
		if not hex is String or not Color.html_is_valid(hex): return false
	if not r.get("appearance") is Dictionary or r.appearance.is_empty(): return false
	for key in r.appearance:
		var list: Variant = r.appearance[key]
		if not list is Array or list.is_empty(): return false
		for v in list:
			if not v is String or v.is_empty(): return false
	for key in ["max_outfits", "outfit_name_max"]:
		var n: Variant = r.get(key)
		if not typeof(n) in [TYPE_INT, TYPE_FLOAT] or n != floor(n) or n < 1 or n > 100: return false
	return true

func has_look(look: StringName) -> bool:
	return _looks.has(look)

# --- Fashion (transmog), hide, dye -------------------------------------------------------------

## look &"" clears the fashion look (the gear's own look shows).
func set_fashion(slot: StringName, look: StringName) -> bool:
	if not slots.has(slot) or (look != &"" and not _looks.has(look)): return false
	if fashion(slot) == look: return true
	if look == &"": _fashion.erase(slot)
	else: _fashion[slot] = look
	changed.emit(&"fashion", slot)
	return true

func fashion(slot: StringName) -> StringName:
	return _fashion.get(slot, &"")

func set_hidden(slot: StringName, hidden: bool) -> bool:
	if not slots.has(slot): return false
	if is_hidden(slot) == hidden: return true
	if hidden: _hidden[slot] = true
	else: _hidden.erase(slot)
	changed.emit(&"hidden", slot)
	return true

func is_hidden(slot: StringName) -> bool:
	return _hidden.has(slot)

## color_id &"" clears the channel (the piece's own colour).
func set_dye(slot: StringName, channel: StringName, color_id: StringName) -> bool:
	if not slots.has(slot) or not channels.has(channel): return false
	if color_id != &"" and not palette.has(String(color_id)): return false
	if dye(slot, channel) == color_id: return true
	if color_id == &"":
		if _dye.has(slot):
			_dye[slot].erase(channel)
			if _dye[slot].is_empty(): _dye.erase(slot)
	else:
		if not _dye.has(slot): _dye[slot] = {}
		_dye[slot][channel] = color_id
	changed.emit(&"dye", slot)
	return true

func dye(slot: StringName, channel: StringName) -> StringName:
	return _dye.get(slot, {}).get(channel, &"")

## Colour for a channel, or transparent when not dyed (renderers: keep the piece's own colour).
func dye_color(slot: StringName, channel: StringName) -> Color:
	var id := dye(slot, channel)
	return Color.html(palette[String(id)]) if id != &"" else Color(0, 0, 0, 0)

## What a slot shows: hidden → &"", else the fashion look, else the gear's look.
func shown_look(slot: StringName, gear_look: StringName) -> StringName:
	if is_hidden(slot): return &""
	var f := fashion(slot)
	return f if f != &"" else gear_look

# --- Appearance ---------------------------------------------------------------------------------

func set_appearance(key: StringName, id: StringName) -> bool:
	if not options.has(key) or not options[key].has(String(id)): return false
	if _appearance[key] == id: return true
	_appearance[key] = id
	changed.emit(&"appearance", key)
	return true

func appearance(key: StringName) -> StringName:
	return _appearance.get(key, &"")

# --- Saved outfits ------------------------------------------------------------------------------

## Stores the current look plus gear (slot -> item id, e.g. Inventory equipped ids) in slot index.
func save_outfit(index: int, outfit_name: String, gear: Dictionary) -> bool:
	if index < 0 or index >= max_outfits or outfit_name.strip_edges().is_empty() or outfit_name.length() > name_max: return false
	var g := {}
	for slot in gear:
		var item: Variant = gear[slot]
		if not (slot is String or slot is StringName) or not (item is String or item is StringName) or String(item).is_empty(): return false
		g[String(slot)] = String(item)
	_outfits[index] = {"name": outfit_name.strip_edges(), "gear": g}.merged(_look_state())
	changed.emit(&"outfit", StringName(str(index)))
	return true

func outfit(index: int) -> Dictionary:
	return _outfits[index].duplicate(true) if index >= 0 and index < max_outfits else {}

func clear_outfit(index: int) -> bool:
	if index < 0 or index >= max_outfits or _outfits[index].is_empty(): return false
	_outfits[index] = {}
	changed.emit(&"outfit", StringName(str(index)))
	return true

## Restores the look and equips the gear through the Inventory. Gear slots the outfit does not list are
## emptied (except the main weapon). Items missing from the bag are skipped (that slot keeps what it had); returns false if any was.
func apply_outfit(index: int, inventory: Inventory, attrs: RefCounted) -> bool:
	if index < 0 or index >= max_outfits or _outfits[index].is_empty() or inventory == null or attrs == null: return false
	var o: Dictionary = _outfits[index]
	_load_look_state(o)
	var complete := true
	for slot in Inventory.SLOTS:
		var want: StringName = StringName(o.gear.get(slot, ""))
		if inventory.equipped(slot) == want: continue
		if want == &"":
			if slot != "hands": inventory.unequip(slot, attrs)
		elif not inventory.equip(want, attrs):
			complete = false
	changed.emit(&"outfit", StringName(str(index)))
	return complete

func _look_state() -> Dictionary:
	var dye_out := {}
	for slot in _dye: dye_out[String(slot)] = _dye[slot].duplicate()
	var fashion_out := {}
	for slot in _fashion: fashion_out[String(slot)] = String(_fashion[slot])
	var app := {}
	for key in _appearance: app[String(key)] = String(_appearance[key])
	var hidden := []
	for slot in slots:
		if _hidden.has(slot): hidden.append(String(slot))
	return {"fashion": fashion_out, "hidden": hidden, "dye": _stringify(dye_out), "appearance": app}

func _load_look_state(o: Dictionary) -> void:
	_fashion.clear()
	for slot in o.fashion: _fashion[StringName(slot)] = StringName(o.fashion[slot])
	_hidden.clear()
	for slot in o.hidden: _hidden[StringName(slot)] = true
	_dye.clear()
	for slot in o.dye:
		_dye[StringName(slot)] = {}
		for ch in o.dye[slot]: _dye[StringName(slot)][StringName(ch)] = StringName(o.dye[slot][ch])
	for key in o.appearance: _appearance[StringName(key)] = StringName(o.appearance[key])

static func _stringify(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = _stringify(d[k]) if d[k] is Dictionary else String(d[k])
	return out

# --- Save -----------------------------------------------------------------------------------------

## {"fashion":{slot:look}, "hidden":[slot], "dye":{slot:{channel:color}}, "appearance":{key:id}, "outfits":[{}|{...}]}
func save_data() -> Dictionary:
	var out := _look_state()
	out.outfits = _outfits.duplicate(true)
	return out

## A save block with no fashion, no hidden pieces, no dye, the first option of every appearance key and no outfits.
func default_data() -> Dictionary:
	var app := {}
	for key in options: app[String(key)] = String(options[key][0])
	var outs := []
	for i in max_outfits: outs.append({})
	return {"fashion": {}, "hidden": [], "dye": {}, "appearance": app, "outfits": outs}

## Atomic: validates everything first; on any problem nothing changes.
static func _migrate_look(d: Dictionary) -> void:
	for key in ["fashion", "dye"]:
		if not d.get(key) is Dictionary: continue
		var values: Dictionary = d[key]
		if values.has("head_1") and not values.has("head"): values.head = values.head_1
		for slot in Inventory.RETIRED + Inventory.OLD_HEAD: values.erase(slot)
	if d.get("hidden") is Array:
		var hidden: Array = d.hidden
		if hidden.has("head_1") and not hidden.has("head"): hidden.append("head")
		for slot in Inventory.RETIRED + Inventory.OLD_HEAD:
			while hidden.has(slot): hidden.erase(slot)
	if d.get("gear") is Dictionary:
		d.gear = Inventory.migrate_save({"equipped": d.gear, "bag": {}}).equipped

func load_data(data: Variant) -> bool:
	if slots.is_empty() or not data is Dictionary: return false
	data = data.duplicate(true)
	_migrate_look(data)
	if not _look_valid(data): return false
	var outs: Variant = data.get("outfits")
	if not outs is Array or outs.size() != max_outfits: return false
	for o in outs:
		if not o is Dictionary: return false
		if o.is_empty(): continue
		_migrate_look(o)
		if not o.get("name") is String or o.name.strip_edges().is_empty() or o.name.length() > name_max: return false
		if not o.get("gear") is Dictionary or not _look_valid(o): return false
		for slot in o.gear:
			if not slot in Inventory.SLOTS or not o.gear[slot] is String or o.gear[slot].is_empty(): return false
	_load_look_state(data)
	for key in options:
		if not data.appearance.has(String(key)): _appearance[key] = StringName(options[key][0])
	_outfits = outs.duplicate(true)
	changed.emit(&"outfit", &"load")
	return true

func _look_valid(d: Dictionary) -> bool:
	for key in ["fashion", "dye", "appearance"]:
		if not d.get(key) is Dictionary: return false
	if not d.get("hidden") is Array: return false
	for slot in d.fashion:
		if not slots.has(StringName(slot)) or not d.fashion[slot] is String or not _looks.has(StringName(d.fashion[slot])): return false
	for slot in d.hidden:
		if not slot is String or not slots.has(StringName(slot)): return false
	for slot in d.dye:
		if not slots.has(StringName(slot)) or not d.dye[slot] is Dictionary: return false
		for ch in d.dye[slot]:
			if not channels.has(StringName(ch)) or not d.dye[slot][ch] is String or not palette.has(d.dye[slot][ch]): return false
	for key in d.appearance:
		if not options.has(StringName(key)) or not options[StringName(key)].has(d.appearance[key]): return false
	return true
