extends "res://src/game/level.gd"
## THE DELIVERY: a kiosk's journey from the distribution warehouse to the shop
## floor, early on a fine evening. Made for one mode, KIOSK RUN.
##
## The level runs west to east in three parts: the warehouse and its yard, the
## road, and the retail park with its mall and the optician's at the far end.
## The scene file (written by tools/gen_delivery.py from the layout in
## tools/blender/build_delivery.py) holds the modelled parts, their collision,
## the truck and the markers. This script gives the parts their lit materials
## and adds the ground, the sky and the lamps; it gives the truck its collision
## (on every machine, servers too); and it answers the mode's questions: where
## the route runs, where the truck is, where its tail lift and its deck are,
## where the kiosk is to stand, and where each side comes in at each stage.
## The mode moves the truck and the lift; nothing here moves by itself.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const GroundShader := preload("res://levels/delivery/ground.gdshader")
const SkyShader := preload("res://levels/delivery/sky.gdshader")

## The truck, in its own space: nose along -Z, origin on the ground under the middle of the lowered
## tail lift. These are tools/blender/build_delivery.py's numbers.
const LIFT_HALF := Vector2(1.1, 0.8)       # the platform: half its width, half its length
const LIFT_T := 0.05
const DECK := 0.95
const BODY_HW := 1.25
const BODY_Z0 := -0.8                      # the open back of the box
const BODY_Z1 := -6.6
const BODY_TOP := 3.85
const CAB_Z1 := -8.85
const CAB_TOP := 2.85
const BED_Z := -3.4                        # where the crate rides
const CONTAINER_PAINT: Array[String] = ["2f5f8f", "8f3b2a", "3f6b4c", "c7672a", "76828f", "2c7a7a"]
const CAR_PAINT: Array[String] = ["8f2a2a", "d9dce0", "2c4f7a", "3a3d44", "c9a227", "46705a", "e6e8ea", "6b4a8f", "b5532a", "1d1f24"]

var _truck: Node3D
var _lift: Node3D
var _truck_body: AnimatableBody3D
var _lift_shape: CollisionShape3D
var _mats: Dictionary = {}


func _ready() -> void:
	_truck = $Truck
	_lift = $Truck/TailLift
	_build_bodies()                  # the server needs these too: the truck stops shots and carries players
	if DisplayServer.get_name() == "headless":
		return                       # a dedicated server or a test: collision and markers are all it needs
	_mats = _materials()
	_dress(self, _mats)
	for mi in $Parts/Backdrop.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := 0
	for child in $Boxes.get_children():
		_dress(child, {"cont": _surface(Color(CONTAINER_PAINT[(n * 5 + 1) % CONTAINER_PAINT.size()]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
		n += 1
	n = 0
	for child in $Cars.get_children():
		_dress(child, {"car_paint": _surface(Color(CAR_PAINT[(n * 3) % CAR_PAINT.size()]), 0.28, 0.45, 0, Color.BLACK, 0.12)})
		n += 1
	_build_ground()
	_build_light()
	_build_lamps()
	_build_truck_lights()


# ------------------------------------------------------------ what the mode asks

## The way the kiosk goes, as three lines of points on the ground in world space: HAUL 1 (packing bench to
## the middle of the tail lift), DRIVE (the path of the truck's origin), HAUL 2 (tail lift to the install
## bay). Each starts where the one before ends.
func payload_route() -> Array:
	var h1 := PackedVector3Array()
	var dr := PackedVector3Array()
	var h2 := PackedVector3Array()
	var marks: Array = $Route.get_children()
	marks.sort_custom(func(a: Node, b: Node) -> bool: return str(a.name) < str(b.name))
	for m: Node3D in marks:
		match str(m.name).get_slice("_", 0):
			"h1":
				h1.append(m.global_position)
			"dr":
				dr.append(m.global_position)
			"h2":
				h2.append(m.global_position)
	return [h1, dr, h2]


## The truck. Its origin is on the ground under the middle of its lowered tail lift; it faces along its -Z.
func payload_truck() -> Node3D:
	return _truck


## Raises and lowers the tail lift: 0 on the ground, 1 level with the deck.
func truck_lift(amount: float) -> void:
	var h := clampf(amount, 0.0, 1.0) * (DECK - LIFT_T)
	_lift.position.y = h
	if _lift_shape != null:
		_lift_shape.position.y = h + LIFT_T * 0.5


## The middle of the tail lift's top surface, where it is now.
func truck_lift_point() -> Vector3:
	return _lift.global_transform * Vector3(0, LIFT_T, 0)


## Where the crate rides: on the deck, well inside the box.
func truck_bed_point() -> Vector3:
	return _truck.global_transform * Vector3(0, DECK, BED_Z)


## Where the kiosk finally stands: on the floor of the install bay, facing along its -Z down the shop.
func payload_install() -> Transform3D:
	return ($Stations/kiosk_install as Node3D).global_transform


## Where a side comes in at a stage. side 0 = violet (delivering), 1 = orange (stopping them);
## group 0 = the warehouse, 1 = the road, 2 = the retail park.
func payload_spawns(side: int, group: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var prefix := "%s%d_" % ["v" if side == 0 else "a", group]
	for child in $Spawns.get_children():
		if str(child.name).begins_with(prefix):
			out.append((child as Node3D).global_transform)
	return out


## Gives anything made from this level's models (the kiosk's crate, say) the level's lit materials.
func dress(node: Node) -> void:
	if not _mats.is_empty():
		_dress(node, _mats)


# ----------------------------------------------------------- the truck's solids

## The solid half of the truck: boxes that go where it goes. Built on every machine.
func _build_bodies() -> void:
	_truck_body = AnimatableBody3D.new()
	_truck_body.name = "Body"
	_truck_body.sync_to_physics = false
	var mid_z := (BODY_Z0 + BODY_Z1) * 0.5
	var long := BODY_Z0 - BODY_Z1
	var wall_h := BODY_TOP - DECK
	var parts: Array = [
		[Vector3(0, (0.25 + DECK) * 0.5, mid_z), Vector3(BODY_HW * 2.0, DECK - 0.25, long)],                          # chassis and deck
		[Vector3(-BODY_HW + 0.03, DECK + wall_h * 0.5, mid_z), Vector3(0.06, wall_h, long)],                           # the box's sides
		[Vector3(BODY_HW - 0.03, DECK + wall_h * 0.5, mid_z), Vector3(0.06, wall_h, long)],
		[Vector3(0, BODY_TOP - 0.035, mid_z), Vector3(BODY_HW * 2.0, 0.07, long)],                                     # its roof
		[Vector3(0, DECK + wall_h * 0.5, BODY_Z1 + 0.04), Vector3(BODY_HW * 2.0, wall_h, 0.08)],                       # its bulkhead
		[Vector3(0, BODY_TOP - 0.18, BODY_Z0 - 0.15), Vector3(BODY_HW * 2.0, 0.22, 0.3)],                              # the shutter's header over the open back
		[Vector3(-BODY_HW + 0.06, DECK + wall_h * 0.5, BODY_Z0 - 0.07), Vector3(0.12, wall_h, 0.14)],                  # the rear frame's posts
		[Vector3(BODY_HW - 0.06, DECK + wall_h * 0.5, BODY_Z0 - 0.07), Vector3(0.12, wall_h, 0.14)],
		[Vector3(0, (0.25 + CAB_TOP) * 0.5, (BODY_Z1 + CAB_Z1) * 0.5), Vector3(2.4, CAB_TOP - 0.25, BODY_Z1 - CAB_Z1)],  # the cab
		[Vector3(0, (CAB_TOP + 3.6) * 0.5, -7.475), Vector3(2.2, 3.6 - CAB_TOP, 1.45)],                                # the pod over it
	]
	for part: Array in parts:
		var box := BoxShape3D.new()
		box.size = part[1]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = part[0]
		_truck_body.add_child(shape)
	var plate := BoxShape3D.new()
	plate.size = Vector3(LIFT_HALF.x * 2.0, LIFT_T, LIFT_HALF.y * 2.0 - 0.1)
	_lift_shape = CollisionShape3D.new()
	_lift_shape.name = "Lift"
	_lift_shape.shape = plate
	_lift_shape.position = Vector3(0, LIFT_T * 0.5, 0.05)
	_truck_body.add_child(_lift_shape)
	_truck.add_child(_truck_body)


## Headlamps, tail lamps and the light in the load space.
func _build_truck_lights() -> void:
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 0.95, CAB_Z1 - 0.1)
	beam.light_color = Color("fff1d6")
	beam.light_energy = 5.0
	beam.spot_range = 22.0
	beam.spot_angle = 30.0
	beam.rotation.x = deg_to_rad(-4.0)
	_truck.add_child(beam)
	var inside := OmniLight3D.new()
	inside.position = Vector3(0, BODY_TOP - 0.5, BED_Z)
	inside.light_color = Color("f0f4ff")
	inside.light_energy = 1.4
	inside.omni_range = 4.5
	_truck.add_child(inside)
	var tail := OmniLight3D.new()
	tail.position = Vector3(0, 0.8, 1.4)
	tail.light_color = Color("ff3a28")
	tail.light_energy = 0.6
	tail.omni_range = 3.5
	_truck.add_child(tail)


# ---------------------------------------------------------------- materials

func _surface(albedo: Color, roughness: float, metallic := 0.0, pattern := 0, second := Color.BLACK, grime := 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Surface
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("second", second)
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("metallic", metallic)
	m.set_shader_parameter("grime", grime)
	return m


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.80, 0.86, 0.20)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _materials() -> Dictionary:
	return {
		# the warehouse and the yard
		"concrete": _surface(Color("8f8f8a"), 0.85, 0.0, 0, Color.BLACK, 0.35),
		"panel": _surface(Color("c2c8cc"), 0.55, 0.1, 0, Color.BLACK, 0.30),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.15),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.10),
		"roof": _surface(Color("8d9296"), 0.60, 0.25, 0, Color.BLACK, 0.20),
		"hazard": _surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.30),
		"shutter": _surface(Color("75808e"), 0.45, 0.45, 0, Color.BLACK, 0.30),
		"fence": _surface(Color("a9aba8"), 0.80, 0.0, 0, Color.BLACK, 0.45),
		"plywood": _surface(Color("dccba0"), 0.75, 0.0, 2, Color("c2ad7c"), 0.18),
		"timber": _surface(Color("c8b084"), 0.80, 0.0, 2, Color("a88e5e"), 0.20),
		"strap": _surface(Color("17181c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"strap_green": _surface(Color("3f6b4c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"chrome": _surface(Color("c9ced9"), 0.25, 0.9, 0, Color.BLACK, 0.0),
		"deckplate": _surface(Color("7a8490"), 0.55, 0.30, 0, Color.BLACK, 0.20),
		"rack_blue": _surface(Color("284f9f"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"rack_orange": _surface(Color("f07f28"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"carton": _surface(Color("b08a5a"), 0.85, 0.0, 0, Color.BLACK, 0.12),
		"wrap": _surface(Color("c3d0d8"), 0.22, 0.1, 0, Color.BLACK, 0.05),
		"enamel": _surface(Color("e6e8ea"), 0.45, 0.1, 0, Color.BLACK, 0.10),
		"warn": _surface(Color("c8291f"), 0.45, 0.1, 0, Color.BLACK, 0.15),
		"accent": _surface(Color("5736d9"), 0.50, 0.1, 0, Color.BLACK, 0.06),
		"rubber": _surface(Color("17181c"), 0.90, 0.0, 0, Color.BLACK, 0.10),
		"tyre": _surface(Color("141416"), 0.92, 0.0, 0, Color.BLACK, 0.05),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
		"cont": _surface(Color("2f5f8f"), 0.55, 0.3, 0, Color.BLACK, 0.45),
		"cont_trim": _surface(Color("23262d"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"rust": _surface(Color("7a4326"), 0.90, 0.15, 0, Color.BLACK, 0.45),
		"kiosk": _surface(Color("c4c8d0"), 0.45, 0.15, 0, Color.BLACK, 0.20),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.05),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"glow": _glow(Color("5eecff"), 2.0),
		"lamp": _glow(Color("fff0cf"), 3.2),
		# the street
		"brick": _surface(Color("8f4a36"), 0.88, 0.0, 1, Color("b9b2a6"), 0.30),
		"brick_b": _surface(Color("b39a6e"), 0.88, 0.0, 1, Color("8a8478"), 0.30),
		"render_a": _surface(Color("d3c7a6"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_b": _surface(Color("8fa5ab"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_c": _surface(Color("c4836a"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_d": _surface(Color("86917a"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"shop_a": _surface(Color("1f5a54"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_b": _surface(Color("7d262a"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_c": _surface(Color("22336b"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_d": _surface(Color("c79a26"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"pane": _surface(Color("1a242c"), 0.10, 0.6, 0, Color.BLACK, 0.0),
		"window_lit": _glow(Color("ffd08a"), 1.5),
		"glass": _glass(),
		"bin": _surface(Color("2a5a3a"), 0.6, 0.1, 0, Color.BLACK, 0.30),
		"cone": _surface(Color("f2641c"), 0.6, 0.0, 0, Color.BLACK, 0.20),
		"leaf": _plain(Color("3d6a3a"), 0.95),
		"trunk": _plain(Color("3a2b20"), 0.95),
		"soil": _plain(Color("33271e"), 0.95),
		"far": _plain(Color("4a4a60"), 0.95),
		"far_lit": _glow(Color("ffcf8a"), 1.1),
		# vehicles
		"truck_paint": _surface(Color("e9ebee"), 0.35, 0.2, 0, Color.BLACK, 0.10),
		"truck_cab": _surface(Color("5736d9"), 0.30, 0.3, 0, Color.BLACK, 0.06),
		"car_paint": _surface(Color("8f2a2a"), 0.28, 0.45, 0, Color.BLACK, 0.12),
		"tail_lamp": _glow(Color("d81c14"), 1.1),
		"head_lamp": _glow(Color("fff3da"), 1.6),
		# signs and their lettering
		"sign_dark": _surface(Color("15171c"), 0.6, 0.2, 0, Color.BLACK, 0.0),
		"sign_light": _surface(Color("e4e4de"), 0.6, 0.1, 0, Color.BLACK, 0.05),
		"letter_white": _glow(Color("f2f2ec"), 0.55),
		"letter_dark": _plain(Color("17181c"), 0.6),
		"letter_violet": _glow(Color("8f6bff"), 1.3),
		"letter_mint": _glow(Color("7df0c8"), 1.2),
		"letter_amber": _glow(Color("ffc44d"), 1.2),
		# the mall
		"mall_wall": _surface(Color("dedbd2"), 0.70, 0.0, 0, Color.BLACK, 0.10),
		"mall_trim": _surface(Color("1a6a6e"), 0.40, 0.2, 0, Color.BLACK, 0.06),
		"ceiling": _surface(Color("e9e9e4"), 0.85, 0.0, 0, Color.BLACK, 0.0),
		"wood": _surface(Color("a8793f"), 0.55, 0.0, 2, Color("8a6030"), 0.08),
		"mint": _surface(Color("8fdcc2"), 0.45, 0.1, 0, Color.BLACK, 0.04),
		"display": _glow(Color("fbf6ea"), 0.9),
		"cushion": _surface(Color("2f7f80"), 0.9, 0.0, 0, Color.BLACK, 0.05),
		"frame_a": _surface(Color("17181c"), 0.3, 0.3, 0, Color.BLACK, 0.0),
		"frame_b": _surface(Color("b98a2c"), 0.3, 0.8, 0, Color.BLACK, 0.0),
		"frame_c": _surface(Color("9c2a35"), 0.3, 0.3, 0, Color.BLACK, 0.0),
	}


## Swaps each imported material for the world material of the same name.
func _dress(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src != null and mats.has(src.resource_name):
				mi.set_surface_override_material(i, mats[src.resource_name])
	for child in node.get_children():
		_dress(child, mats)


# ------------------------------------------------------- ground, sky, light

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(560.0, 420.0)
	var mat := ShaderMaterial.new()
	mat.shader = GroundShader
	# the painted line: the three parts of the route end to end, each join given once
	var lines := payload_route()
	var flat := PackedVector2Array()
	var road_first := 0
	var road_last := 0
	for k in lines.size():
		var line: PackedVector3Array = lines[k]
		if k == 1:
			road_first = flat.size() - 1
		for i in line.size():
			if k > 0 and i == 0:
				continue
			flat.append(Vector2(line[i].x, line[i].z))
		if k == 1:
			road_last = flat.size() - 1
	var count := flat.size()
	flat.resize(80)
	mat.set_shader_parameter("route", flat)
	mat.set_shader_parameter("route_n", count)
	mat.set_shader_parameter("road_first", road_first)
	mat.set_shader_parameter("road_last", road_last)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)


func _build_light() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b3b6d6")          # evening fill: shade is lilac, never black
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.6
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.5
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.85
	env.fog_enabled = true                             # a little warm haze down the length of the road
	env.fog_light_color = Color("d9c2a8")
	env.fog_density = 0.0022
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun is low in the west-south-west, behind the warehouse: it rakes down the road, lays long
	# shadows across it, and lights the front of the mall.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.90, -0.44, -0.30), Vector3.UP)
	sun.light_color = Color("ffd9aa")
	sun.light_energy = 1.7
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06


## One light for every marker under Lamps (tools/blender/build_delivery.py puts a fitting at each).
func _build_lamps() -> void:
	for mark: Node3D in $Lamps.get_children():
		var light: Light3D
		if str(mark.name).begins_with("spot"):
			var spot := SpotLight3D.new()
			spot.rotation.x = -PI / 2.0
			spot.spot_range = float(mark.get_meta("reach", 10.0))
			spot.spot_angle = float(mark.get_meta("angle", 60.0))
			spot.spot_attenuation = 1.1
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = float(mark.get_meta("reach", 8.0))
			light = omni
		light.light_color = Color(str(mark.get_meta("color", "ffffff")))
		light.light_energy = float(mark.get_meta("energy", 1.0))
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 15.0
		mark.add_child(light)
