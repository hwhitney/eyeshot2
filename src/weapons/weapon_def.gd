class_name WeaponDef
extends Resource
## One weapon. The single definition both the server (hit resolution) and the
## client (viewmodel, HUD card) read. Every weapon ships a condition: damage is
## low on purpose and the debuff is the payload.

enum Slot { MELEE, SIDEARM, HEAVY }

@export var id: StringName
@export var display_name: String
@export var slot: Slot = Slot.MELEE
@export var damage: int = 1
@export var interval_ms: int = 300
## 0 = no magazine (melee).
@export var magazine: int = 0
## Spare rounds granted when the weapon (or another copy of it) is picked up.
@export var reserve: int = 0
@export var reload_ms: int = 0
## Melee reach in metres from the attacker's eye; 0 for guns.
@export var melee_range: float = 0.0
## Hitscan reach in metres; 0 for melee.
@export var gun_range: float = 0.0
## &"hitscan": one ray. &"cone": everyone inside cone_deg of the aim, out to gun_range.
## &"rocket": a projectile that flies ROCKET_PATH and bursts (see splash_radius).
## &"bolts": two slow bolts from prongs set apart, angled in so their paths cross (see cross_m).
@export var fire_mode: StringName = &"hitscan"
## Half-angle of a cone weapon's blast, in degrees.
@export var cone_deg: float = 0.0
## Rockets: blast radius in metres. `damage` is dealt at the centre, falling to
## splash_min_damage at the edge; the shooter takes half. Conditions apply to all caught.
@export var splash_radius: float = 0.0
@export var splash_min_damage: int = 0
## Rocket flight speed, metres per second.
@export var rocket_speed: float = 0.0
## Shove given to anyone caught at the centre of the blast, metres per second.
@export var knockback: float = 0.0
## What right mouse does with this weapon:
##   &"stab"      melee: a straight stab instead of a slash (same attack to the server)
##   &"scope"     brings the scope to the eye (see scope_fov)
##   &"spin"      turns the barrels without firing, so the first round is ready
##   &"overdose"  one exact shot that spends alt_cost rounds, hits harder and applies its condition twice
##   &"axis"      held: the bolt weapon's line of bolts turns. (Its width breathes between cone_min_deg and
##                cone_deg by itself; the trigger fires whatever width it is at that moment.)
##   &"slug"      a bolt weapon's single heavy bolt, straight down the aim; spends alt_cost
##   &"airblast"  a puff that does no damage but throws everyone in the cone back; spends alt_cost
##   &"detonate"  bursts this player's rockets where they are
##   &"focus"     held: the bolts cross at cross_far_m instead of cross_m
##   &"flash"     a flash bulb: everyone in front who is looking at the shooter is dazzled; spends alt_cost
##   &"lance"     a beam weapon's whole remaining charge in one exact shot; needs at least alt_cost
##   &"plate"     stands a test plate 1.6 m ahead: a disc that stops shots and people for PLATE_S; spends alt_cost
##   &"mine"      a rocket weapon's blob that clings where it lands and bursts when someone comes near; spends alt_cost
##   &"dash"      throws the shooter forward along the aim; spends alt_cost
##   &"bank"      one exact shot that skips off the first wall, floor or ceiling it meets and carries on, for alt_damage; spends alt_cost
##   &"other"     the same shot as left mouse, but it carries alt_conditions instead (the other eye); spends alt_cost
##   &"kick"      a blank: throws the shooter back along the barrel and everyone in the cone away; spends alt_cost
@export var alt: StringName = &""
## Rounds the right-mouse action spends, and the pause after it.
@export var alt_cost: int = 0
@export var alt_interval_ms: int = 0
## Scoped weapons: the field of view through the scope, degrees (0 = no scope).
## Held to the eye the shot is exact; from the hip it uses spread_deg.
@export var scope_fov: float = 0.0
## Bolt weapons: how far out the two bolts cross, normally and with right mouse held, metres;
## how far apart the prongs are; and how fast a bolt flies.
@export var cross_m: float = 0.0
@export var cross_far_m: float = 0.0
@export var prong_gap: float = 0.0
@export var bolt_speed: float = 0.0
## Bolt weapons: how many bolts one pull of the trigger sends, fanned in a level
## line cone_deg wide. The &"slug" secondary sends a single bolt of alt_damage instead.
@export var bolt_count: int = 1
@export var alt_damage: int = 0
## The narrowest the breathing line of bolts gets; cone_deg is the widest.
@export var cone_min_deg: float = 0.0
## The magazine refills on its own, one round every this many ms (0 = it does not). Such a
## weapon has no spare rounds and is never reloaded.
@export var recharge_ms: int = 0
## Barrels must spin this long with the trigger held before the first shot. 0 = none.
@export var spinup_ms: int = 0
## Movement speed multiplier while the barrels are turning.
@export var move_scale: float = 1.0
## Cone half-angle in degrees when standing still; grows with movement.
@export var spread_deg: float = 0.0
## Upward kick per shot in degrees. Part of it stays until the player pulls down.
@export var recoil_deg: float = 0.0
## A melee hit from behind kills outright.
@export var backstab_kills: bool = false
## Condition ids applied to the victim on every hit (see data/conditions).
@export var conditions: Array[StringName] = []
## What the &"other" secondary applies instead.
@export var alt_conditions: Array[StringName] = []
## Gun effect card, in clinical units.
@export var card_lines: PackedStringArray = []


func is_melee() -> bool:
	return magazine == 0
