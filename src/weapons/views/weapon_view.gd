extends Node3D
## Base for a weapon as held in first person. The viewmodel owns the arms and
## the walk bob; a view owns its weapon model and its own animation, and tells
## the viewmodel how to move the whole right-hand rig and where the left hand
## should be.

## Where the right mitt is, in rig space. Views place their model around it.
const HAND := Vector3(0.23, -0.25, -0.64)

## Every gun's barrel points at this spot on the line of sight, 7 m out, so a
## tracer leaving the muzzle carries on along the barrel toward the crosshair.
const AIM_POINT := Vector3(0.0, 0.0, -7.0)

## Where this weapon's grip is, in rig space: the right hand closes round it.
var hand_at := HAND
## How far the right fist is cocked forward at the wrist, radians. 0 = square to the forearm.
var wrist := 0.0
## Right mouse is held on a weapon whose secondary is a held state (far focus). Set by the viewmodel.
var focus := false
## The axis a line weapon is set to, degrees (0 level, 90 upright). Set by the viewmodel.
var axis_deg := 0.0
## How wide that line is right now, 0 (narrowest) to 1 (widest). Set by the viewmodel.
var spread := 1.0
## Set by the viewmodel just before attack(): this is the alternate attack (right mouse).
var alt := false
## How far each hand is open: 0 = closed round a grip, 1 = fingers spread.
var grip_open := 0.0
var left_grip_open := 0.0
## Optional: the direction the grip must run, in rig space. Zero = just use `wrist`.
var grip_dir := Vector3.ZERO
## Set when the view changes hand_at / grip_dir as it animates, so the arm is re-posed every frame.
var live_grip := false
## Set by the viewmodel: the direction the fist's grip runs (out of the thumb side), in rig space.
var grip_axis := Vector3.UP

## The node (parented to the camera) that hosts this view.
var host: Node3D
var mats: Dictionary

## Read by the viewmodel every frame.
var rig_offset := Vector3.ZERO
var rig_rotation := Vector3.ZERO
## When use_rig_basis is set, the rig is turned by this instead of rig_rotation
## (for motions worked out from where a point on the weapon has to be).
var rig_basis := Basis.IDENTITY
var use_rig_basis := false
var left_hand_on := false
var left_hand_pos := Vector3.ZERO      ## in host (camera) space
## 0..1: how far a spin-up weapon's barrels are up to speed. Set by the viewmodel.
var spin := 0.0


## Called once the right hand has closed round the grip (hand_at, wrist) and grip_axis is known.
func gripped() -> void:
	pass


func attack() -> void:
	pass


func reload(_seconds: float) -> void:
	pass


## Hold an attack at a fixed point, 0..1 (look-dev screenshots).
func freeze_attack_at(_t: float) -> void:
	pass


## Hold a reload at a fixed point (look-dev screenshots).
func freeze_reload_at(_t: float) -> void:
	pass


func set_ammo(_mag: int, _capacity: int) -> void:
	pass


## Where tracers leave this weapon, in world space.
func muzzle() -> Vector3:
	return global_position


func animate(_delta: float) -> void:
	pass


func _no_shadows() -> void:
	for mi: Node in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
