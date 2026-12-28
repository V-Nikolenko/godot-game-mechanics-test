extends Node

## EPIC_01's LoadoutManager: which 3 Main and 3 Sub weapons are equipped, and which of each is active.
## Access anywhere: LoadoutState.get_active_id(LoadoutState.Kind.MAIN)
##                  LoadoutState.assign(LoadoutState.Kind.SUB, 2, &"homing_missile")
##                  LoadoutState.cycle(LoadoutState.Kind.MAIN)
##
## It holds ids only and knows nothing about how a weapon behaves. `&""` is an empty slot. Main ids are
## `UpgradeState.ALL_IDS`, sub ids `SubWeaponResource.ALL_IDS`. Slots are 0..2 here and 1..3 on screen.
## The active index of a kind always points at an occupied slot, or is -1 when all three are empty.
##
## The first loadout is chosen once per profile and saved at once. A saved entry that is no longer valid loads
## as an empty slot, never as another weapon, and loading never rewrites an existing valid file.
## Registered after UpgradeState: `_ready()` validates against it.

enum Kind { MAIN, SUB }
## Why `check_assign()` would refuse.
enum Reject { OK, BAD_SLOT, UNKNOWN, WRONG_KIND, LOCKED, DUPLICATE, LAST_MAIN }

const SLOT_COUNT := 3
const SAVE_PATH := "user://loadout.cfg"
const SECTION := "loadout"
const VERSION := 1
## Save keys are `<prefix>_0..2` and `<prefix>_active`, indexed by Kind.
const _KEY_PREFIXES: Array[String] = ["main", "sub"]

## After an assign or a clear.
signal slot_changed(kind: int, slot: int, id: StringName)
## The active weapon of that kind changed.
signal active_changed(kind: int, id: StringName)

## A variable so the test run can point it elsewhere (`tests/helpers/loadout_fixture.gd`).
var save_path: String = SAVE_PATH

var _slots: Array = [_empty_slots(), _empty_slots()]  # [Kind] -> Array[StringName], SLOT_COUNT long
var _active: Array = [-1, -1]                         # [Kind] -> slot index, -1 for none


func _ready() -> void:
	_load()


func get_slot(kind: int, slot: int) -> StringName:
	if not _is_slot(kind, slot):
		return &""
	return _slots[kind][slot]


## A copy, always SLOT_COUNT long.
func get_slots(kind: int) -> Array[StringName]:
	if not _is_kind(kind):
		return _empty_slots()
	return _slots[kind].duplicate()


## The slot holding [param id]; -1 when it is not equipped, and for `&""`.
func find_slot(kind: int, id: StringName) -> int:
	if not _is_kind(kind) or id == &"":
		return -1
	return _slots[kind].find(id)


func get_active_index(kind: int) -> int:
	if not _is_kind(kind):
		return -1
	return _active[kind]


func get_active_id(kind: int) -> StringName:
	return get_slot(kind, get_active_index(kind))


## Whether the player may equip [param id] today. Sub-weapons have no unlocks yet: this is where they would go.
func is_available(kind: int, id: StringName) -> bool:
	match kind:
		Kind.MAIN:
			return UpgradeState.is_unlocked(id)
		Kind.SUB:
			return id in SubWeaponResource.ALL_IDS
	return false


## A `Reject` for putting [param id] into the slot; `&""` asks "may this slot be emptied?".
func check_assign(kind: int, slot: int, id: StringName) -> int:
	if not _is_slot(kind, slot):
		return Reject.BAD_SLOT
	if id == &"":
		if kind == Kind.MAIN and _slots[kind][slot] != &"" and _slots[kind].count(&"") == SLOT_COUNT - 1:
			return Reject.LAST_MAIN
		return Reject.OK
	var other_kind: int = Kind.SUB if kind == Kind.MAIN else Kind.MAIN
	if id in _catalogue(other_kind):
		return Reject.WRONG_KIND
	if not id in _catalogue(kind):
		return Reject.UNKNOWN
	if not is_available(kind, id):
		return Reject.LOCKED
	var held := find_slot(kind, id)
	if held != -1 and held != slot:
		return Reject.DUPLICATE
	return Reject.OK


## Puts [param id] into the slot (`&""` empties it). False, and nothing changes, unless `check_assign()` is OK.
func assign(kind: int, slot: int, id: StringName) -> bool:
	if check_assign(kind, slot, id) != Reject.OK:
		return false
	if _slots[kind][slot] == id:
		return true
	var before := get_active_id(kind)
	_slots[kind][slot] = id
	if _active[kind] == -1:
		_active[kind] = slot
	elif _active[kind] == slot and id == &"":
		_active[kind] = _next_occupied(kind, slot)
	_save()
	var active_is_new := get_active_id(kind) != before
	slot_changed.emit(kind, slot, id)
	if active_is_new:
		active_changed.emit(kind, get_active_id(kind))
	return true


func clear(kind: int, slot: int) -> bool:
	return assign(kind, slot, &"")


## Makes the next occupied slot active, wrapping, and returns the active id. With one occupied slot or none,
## nothing changes and nothing is emitted.
func cycle(kind: int) -> StringName:
	if not _is_kind(kind):
		return &""
	var next := _next_occupied(kind, _active[kind])
	if next != -1:
		set_active_slot(kind, next)
	return get_active_id(kind)


## False for an empty slot.
func set_active_slot(kind: int, slot: int) -> bool:
	if get_slot(kind, slot) == &"":
		return false
	if _active[kind] == slot:
		return true
	_active[kind] = slot
	_save()
	active_changed.emit(kind, get_active_id(kind))
	return true


static func _empty_slots() -> Array[StringName]:
	return [&"", &"", &""]


static func _is_kind(kind: int) -> bool:
	return kind == Kind.MAIN or kind == Kind.SUB


static func _is_slot(kind: int, slot: int) -> bool:
	return _is_kind(kind) and slot >= 0 and slot < SLOT_COUNT


func _catalogue(kind: int) -> Array[StringName]:
	return UpgradeState.ALL_IDS if kind == Kind.MAIN else SubWeaponResource.ALL_IDS


## The first occupied slot after [param from], wrapping round to [param from] itself; -1 when all are empty.
## `from == -1` gives the first occupied slot.
func _next_occupied(kind: int, from: int) -> int:
	for step in range(1, SLOT_COUNT + 1):
		var slot := posmod(from + step, SLOT_COUNT)
		if _slots[kind][slot] != &"":
			return slot
	return -1


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "version", VERSION)
	for kind: int in [Kind.MAIN, Kind.SUB]:
		for slot in SLOT_COUNT:
			cfg.set_value(SECTION, "%s_%d" % [_KEY_PREFIXES[kind], slot], String(_slots[kind][slot]))
		cfg.set_value(SECTION, "%s_active" % _KEY_PREFIXES[kind], _active[kind])
	var err := cfg.save(save_path)
	if err != OK:
		push_error("LoadoutState: failed to save '%s' (error %d)" % [save_path, err])


## Emits nothing.
func _load() -> void:
	if not FileAccess.file_exists(save_path):
		_seed()
		return
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err != OK:
		push_warning("LoadoutState: cannot read '%s' (error %d), starting a new loadout" % [save_path, err])
		_seed()
		return
	## Empty and garbage text both load "OK", with no sections.
	if not cfg.has_section(SECTION):
		push_warning("LoadoutState: no [%s] section in '%s', starting a new loadout" % [SECTION, save_path])
		_seed()
		return
	## `version` is not read: there is only one format, and another number alone says nothing about the slots.
	for kind: int in [Kind.MAIN, Kind.SUB]:
		_read_kind(cfg, kind)


## The first loadout of a profile: the first three available weapons of each kind, saved at once so that it is
## chosen only once.
func _seed() -> void:
	var available: Array = [UpgradeState.unlocked_ids(), SubWeaponResource.ALL_IDS]
	for kind: int in [Kind.MAIN, Kind.SUB]:
		var slots := _empty_slots()
		for slot in mini(SLOT_COUNT, available[kind].size()):
			slots[slot] = available[kind][slot]
		_slots[kind] = slots
		_active[kind] = _next_occupied(kind, -1)
	_save()


## Every entry that cannot be used leaves its slot empty; no other weapon takes its place.
func _read_kind(cfg: ConfigFile, kind: int) -> void:
	var slots := _empty_slots()
	for slot in SLOT_COUNT:
		var key := "%s_%d" % [_KEY_PREFIXES[kind], slot]
		if not cfg.has_section_key(SECTION, key):
			continue
		var raw: Variant = cfg.get_value(SECTION, key)
		if not (raw is String or raw is StringName):
			push_warning("LoadoutState: '%s' is not a weapon id, leaving the slot empty" % key)
			continue
		var id := StringName(raw)
		if id == &"":
			continue
		if not id in _catalogue(kind) or not is_available(kind, id):
			push_warning("LoadoutState: '%s' in '%s' is unknown or not available, leaving the slot empty" % [id, key])
			continue
		if id in slots:
			push_warning("LoadoutState: '%s' in '%s' is equipped twice, leaving the slot empty" % [id, key])
			continue
		slots[slot] = id
	_slots[kind] = slots

	var active: Variant = cfg.get_value(SECTION, "%s_active" % _KEY_PREFIXES[kind], -1)
	if active is int and active >= 0 and active < SLOT_COUNT and slots[active] != &"":
		_active[kind] = active
	else:
		_active[kind] = _next_occupied(kind, -1)
