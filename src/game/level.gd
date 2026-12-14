extends Node3D
## Root script every level scene carries. Exposes what the game needs to know
## about a level without the game reaching into its node tree.

## Playable volume. The server refuses reported positions outside it, and a
## player who falls below it is put back on a spawn point.
@export var bounds := AABB(Vector3(-50, -5, -50), Vector3(100, 30, 100))


## Hand-placed pickups: [{ "kind": StringName, "pos": Vector3 }]. Each child of
## "Pickups" is named "<kind>_<anything>".
func pickup_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var holder := get_node_or_null("Pickups")
	if holder != null:
		for child in holder.get_children():
			if child is Node3D:
				out.append({"kind": StringName(str(child.name).get_slice("_", 0)), "pos": (child as Node3D).global_position})
	# One prize worth fighting over in every real level: 20/10 vision, where the
	# spawn point nearest the middle of the map is (a spot known to be open floor).
	var spawns := spawn_points()
	if spawns.size() >= 8:
		var mid := spawns[0].origin
		for x: Transform3D in spawns:
			if Vector2(x.origin.x, x.origin.z).length() < Vector2(mid.x, mid.z).length():
				mid = x.origin
		out.append({"kind": &"clarity", "pos": mid - Vector3(0, 0.1, 0)})
	return out


## Fixtures: [{ "kind": StringName, "xform": Transform3D }]. Each child of
## "Stations" is named "<kind>_<anything>" and faces along its -Z.
func stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var holder := get_node_or_null("Stations")
	if holder != null:
		for child in holder.get_children():
			if child is Node3D:
				out.append({"kind": StringName(str(child.name).get_slice("_", 0)), "xform": (child as Node3D).global_transform})
	return out


## Things a player can use with E: [{ "kind": StringName, "xform": Transform3D,
## "node": Node3D, "solid": the CollisionShape3D that moves with it, or null }].
## Children of "Props" are matched by the start of their name.
const PROP_KINDS := {"Forklift": &"forklift", "PalletJack": &"jack", "Extinguisher": &"extinguisher", "Desk": &"desk",
	"Cabinet": &"cabinet", "Opened": &"crate", "Breaker": &"breaker", "Whiteboard": &"whiteboard", "Standby": &"standby",
	"Crane": &"crane", "Compactor": &"compactor", "Gate": &"gate",
	"LineSwitch": &"line", "Welder": &"welder", "Paint": &"paint", "Lift": &"lift",
	"Gantry": &"gantry", "Reefer": &"reefer", "Points": &"points", "Coffee": &"coffee"}

func props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var holder := get_node_or_null("Props")
	if holder == null:
		return out
	for child in holder.get_children():
		for prefix: String in PROP_KINDS:
			if str(child.name).begins_with(prefix) and child is Node3D:
				var solid := get_node_or_null("Solid/%sSolid" % child.name)
				out.append({"kind": PROP_KINDS[prefix], "xform": (child as Node3D).global_transform, "node": child, "solid": solid})
				break
	return out


## Named places the server needs but nobody uses with E (a belt, a lift shaft):
## { name: Transform3D } from the children of "Places".
func places() -> Dictionary:
	var out := {}
	var holder := get_node_or_null("Places")
	if holder != null:
		for child in holder.get_children():
			if child is Node3D:
				out[str(child.name)] = (child as Node3D).global_transform
	return out


func spawn_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var holder := get_node_or_null("Spawns")
	if holder != null:
		for child in holder.get_children():
			if child is Node3D:
				out.append((child as Node3D).global_transform)
	if out.is_empty():
		out.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	return out
