# tour-bond: the game side of systems/tour/tour_ext.gd for bonding (B5 animals + a1 tour).
class_name TourSystems
extends RefCounted
## TourExt asks `systems` for the animal it should bond with and presses
## "bond" / "bondPlay" / "bondExit". This object answers from B5's Wildlife and
## Petting and turns the presses into the same calls the keys make in soljae
## (G / 1 / 2 / Esc: petting.greet, petting.act, petting.act(play), stop_bond).
## Methods TourExt asks for that are not here (sea, cliffs, garden, craft)
## still read as "not connected" and skip with a record.

var player: Object
var journey: Callable  # () -> Dictionary, soljae._jj()
var wildlife: Wildlife
var petting: Petting
var _want := ""  # the species TourExt last asked for; bond presses go to it, not the nearest animal


func _init(p: Object, j: Callable, wild: Wildlife, pet: Petting) -> void:
	player = p
	journey = j
	wildlife = wild
	petting = pet


## TourExt: animal(j, home, species) -> {x, z, alarm, trust} | null
func animal(j: Dictionary, home: int, species: String) -> Variant:
	_want = species
	var a := _find(home, species)
	if a == null:
		return null
	var at: Variant = j.get("animalTrust")
	var trust := int((at as Dictionary).get(a.name, 0)) if at is Dictionary else 0
	return {"x": a.root.position.x, "z": a.root.position.z, "alarm": a.alarm > 0.0, "trust": trust}


## TourExt: farewell(species) -> bool, spring-flight.js farewell still playing.
func farewell(_species: String) -> bool:
	return petting.get("_flight") != null or petting.get("_farewell") != null


## soljae._press() hands these ids here. Returns true when it was a bond press.
func press(id: String) -> bool:
	var j: Dictionary = journey.call()
	match id:
		"bond":
			if _want == "붉은여우" or (_want == "" and _near_fox()):
				petting.greet(player, j, true)
			else:
				_aim(j)
				petting.act(player, j)
		"bondPlay":
			_aim(j)
			petting.act(player, j, true)
		"bondExit":
			petting.stop_bond(true)
		"pet":  # autoplay.js _fox: G
			petting.greet(player, j)
		"belly", "playFox":  # , and . (soljae._animal_keys)
			if Wildlife.truthy(Wildlife.pet_of(j).get("tamed")) and _near_fox():
				petting.pet(player, j, "belly" if id == "belly" else "play")
		_:
			return false
	return true


func _find(home: int, species: String) -> Wildlife.Animal:
	if species.begins_with("물고기"):
		# bond.js brook fish: the bank spot Petting itself would pick (null when off the stream).
		return petting.call("_brook_target", player) if int(player.ground) == home else null
	var best: Wildlife.Animal = null
	var gap := INF
	var list: Array[Wildlife.Animal] = []
	list.append_array(wildlife.animals)
	list.append_array(petting.pets)
	if petting.resident.island == home:
		list.append(petting.resident)
	for a in list:
		if a == null or a.root == null or a.name != species or a.island != home:
			continue
		var d := Vector2(a.root.position.x - player.x, a.root.position.z - player.z).length()
		if d < gap:
			gap = d
			best = a
	return best


func _near_fox() -> bool:
	return wildlife.hint(player, journey.call()) != ""


## Petting picks the nearest animal; point it at the tour's own species first.
func _aim(j: Dictionary) -> void:
	if petting.bond_kind != "" or _want == "" or _want.begins_with("물고기"):
		return
	var a := _find(int(player.ground), _want)
	if a == null or a == petting.target:
		return
	petting.target = a
	var at: Variant = j.get("animalTrust")
	petting.trust = int((at as Dictionary).get(a.name, 0)) if at is Dictionary else 0
