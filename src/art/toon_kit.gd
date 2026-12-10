extends RefCounted
## Makes materials for the shared toon shader and applies them to imported
## models by material name. The names are the contract with the Blender
## scripts in tools/blender/ (see kit.py PALETTE).

const ToonShader := preload("res://art/shaders/toon.gdshader")


static func make(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ToonShader
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


## The standard named set. `body` is the player's colour.
static func standard(body_color: Color) -> Dictionary:
	return {
		"body": make({"albedo": body_color, "gloss": 60.0, "glint_strength": 0.22}),
		"dark": make({"albedo": Color("34343f"), "gloss": 40.0, "glint_strength": 0.5, "rim_strength": 0.9}),
		"sclera": make({"albedo": Color("f6f3ec"), "gloss": 180.0, "glint_strength": 2.2, "occlusion": 0.22, "mid_strength": 0.15}),
		"chrome": make({"albedo": Color("c9ced9"), "gloss": 90.0, "glint_strength": 1.8, "rim_strength": 0.8, "mid_strength": 0.45}),
		"accent": make({"albedo": Color("5736d9"), "gloss": 60.0, "glint_strength": 0.3}),
		"flesh": make({"albedo": Color("e58aa0"), "gloss": 30.0, "glint_strength": 0.35, "rim_strength": 0.6, "rim_color": Color("ffd9d0")}),
		"flesh_dark": make({"albedo": Color("b85c78"), "gloss": 30.0, "glint_strength": 0.3}),
		"glow": make({"albedo": Color("5eecff"), "emission": Color("5eecff"), "emission_energy": 2.6}),
		"enamel": make({"albedo": Color("eceef2"), "gloss": 70.0, "glint_strength": 0.9, "occlusion": 0.2}),
		"rubber": make({"albedo": Color("e0662e"), "gloss": 25.0, "glint_strength": 0.35, "rim_strength": 0.5}),
		"cloud": make({"albedo": Color("dfe8e2"), "gloss": 120.0, "glint_strength": 1.6, "emission": Color("cfe0d8"), "emission_energy": 0.25}),
		"blue": make({"albedo": Color("2f7df2"), "gloss": 90.0, "glint_strength": 1.2, "rim_strength": 0.7}),
		"warn": make({"albedo": Color("ff4b4b"), "emission": Color("ff4b4b"), "emission_energy": 0.8}),
	}


## Replaces every surface whose imported material name is a key of `mats`.
static func dress(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src != null and mats.has(src.resource_name):
				mi.set_surface_override_material(i, mats[src.resource_name])
	for child in node.get_children():
		dress(child, mats)
