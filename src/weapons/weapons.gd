extends RefCounted
## The weapon registry: every WeaponDef in the game, looked up by id.

const ALL: Array[WeaponDef] = [
	preload("res://data/weapons/penlight.tres"),
	preload("res://data/weapons/opiagun.tres"),
	preload("res://data/weapons/tonometer.tres"),
	preload("res://data/weapons/gatling.tres"),
	preload("res://data/weapons/cannon.tres"),
	preload("res://data/weapons/compliance.tres"),
	preload("res://data/weapons/astigmatism.tres"),
	preload("res://data/weapons/dilator.tres"),
	preload("res://data/weapons/nystag.tres"),
	preload("res://data/weapons/occluder.tres"),
	preload("res://data/weapons/flipper.tres"),
	preload("res://data/weapons/macular.tres"),
	preload("res://data/weapons/kerato.tres"),
	preload("res://data/weapons/ishihara.tres"),
	preload("res://data/weapons/detacher.tres"),
	preload("res://data/weapons/desiccator.tres"),
]
## Everyone spawns holding only this.
const SPAWN_WEAPON := &"penlight"


static func get_def(id: StringName) -> WeaponDef:
	for w in ALL:
		if w.id == id:
			return w
	return null


static func is_weapon(id: StringName) -> bool:
	return get_def(id) != null
