## INVARIANT test: the sub-weapon catalogue (`SubWeaponResource.ALL_IDS`) and the `.tres` files beside it agree. A
## loadout saves ids, so an id without a resource, or a resource no id names, is a weapon that cannot be equipped.
## That every id also fires is `test_rocket_state_launch.gd`'s row.
extends GutTest

const DIR := "res://assault/scenes/player/weapons/sub_weapons"


## What is wrong with [param sub] as the catalogue entry of [param id]; empty = nothing.
func _problems(sub: SubWeaponResource, id: StringName) -> Array[String]:
	if sub == null:
		return ["no resource"]
	var out: Array[String] = []
	if sub.id != id:
		out.append("its id is '%s'" % sub.id)
	if sub.display_name.is_empty():
		out.append("no display_name")
	if sub.icon == null:
		out.append("no icon")
	if sub.hud_icon == null:
		out.append("no hud_icon")
	return out


func test_every_catalogue_id_has_a_complete_resource() -> void:
	assert_gt(SubWeaponResource.ALL_IDS.size(), 0, "precondition: a catalogue")
	for id: StringName in SubWeaponResource.ALL_IDS:
		var path := "%s/%s.tres" % [DIR, id]
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		assert_eq(_problems(SubWeaponResource.load_id(id), id), [] as Array[String], "%s" % id)


func test_every_resource_in_the_folder_is_in_the_catalogue() -> void:
	var found: int = 0
	for file: String in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".tres"):
			continue
		found += 1
		assert_has(SubWeaponResource.ALL_IDS, StringName(file.get_basename()), "%s is not in ALL_IDS" % file)
	assert_eq(found, SubWeaponResource.ALL_IDS.size(), "one resource per id")


func test_no_resource_for_an_empty_or_unknown_id() -> void:
	assert_null(SubWeaponResource.load_id(&""))
	assert_null(SubWeaponResource.load_id(&"nonsense"))


## Boundary: the check above can reject.
func test_the_check_rejects_a_resource_with_a_wrong_id() -> void:
	var good := SubWeaponResource.load_id(&"missile_barrage")
	var wrong := good.duplicate() as SubWeaponResource
	wrong.id = &"homing_missile"
	assert_eq(_problems(good, &"missile_barrage"), [] as Array[String], "control: the shipped one passes")
	assert_eq(_problems(wrong, &"missile_barrage").size(), 1, "a wrong id is rejected")
