extends CanvasLayer
## Draws a VisionState onto the 3D view as a post-process chain. This layer
## sits below the HUD layer, so UI is never blurred, dimmed or tinted.
## Each pass is a full-screen rect reading the screen; a BackBufferCopy before
## each one hands it the previous pass's result.

const OPTICS := preload("res://src/vision/optics.gdshader")
const RETINA := preload("res://src/vision/retina.gdshader")

const DEPTH := preload("res://src/vision/depth.gdshader")

const LAYER := 1
## Blur that does not come from focus (a cloudy lens, a dry cornea) is given in
## "dioptres" too, and drawn as if the pupil were this wide (see px_per_diopter).
## The render layer only the distance camera can see (its full-screen quad lives there).
const DEPTH_LAYER := 20
## The distance picture is this many times smaller than the window each way.
const DEPTH_SCALE := 3
## Defocus does not drain colour from a real eye, so this is off. (The spec
## asked for "slightly desaturated"; restore about 0.28 to get that look back.)
const BARE_DESATURATION := 0.0
const DIPLOPIA_OFFSET_PX := 70.0

var state: VisionState
## The player camera; the monocle lags behind its turns like a worn object.
var camera: Camera3D
## 0..1, driven by the player holding squint.
var squint_target := 0.0

var _squint := 0.0
var _was_squinting := false
var _depth_view: SubViewport
var _depth_cam: Camera3D
var _depth_check := "--depth-check" in OS.get_cmdline_user_args()
var _optics := ShaderMaterial.new()
var _retina := ShaderMaterial.new()
var _clock := 0.0
var _last_look := Vector2.ZERO      # camera yaw, pitch last frame
var _lens_offset := Vector2.ZERO    # monocle drift, in screen heights
var _lens_velocity := Vector2.ZERO
var _chain_swing := Vector2.ZERO
var _chain_velocity := Vector2.ZERO
var _pink := 0.0
## Floaters accumulate with time spent playing: one per 20 s, up to 30, never
## cured. A gentle nudge to take a break. Each is { pos, vel, radius }.
const FLOATER_EVERY_S := 20.0
const FLOATER_MAX := 30
var floater_count_override := -1     # look-dev / tests
var _floaters: Array[Dictionary] = []


func _ready() -> void:
	layer = LAYER
	_optics.shader = OPTICS
	_retina.shader = RETINA
	_add_pass(_optics)
	_add_pass(_retina)
	_build_depth()


## Focus depends on distance, so the eye model needs to know how far away each
## pixel is. A second, small, unlit camera rides on the player's and writes
## that into a picture the blur shader reads.
func _build_depth() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_depth_view = SubViewport.new()
	_depth_view.use_hdr_2d = true
	_depth_view.msaa_3d = Viewport.MSAA_DISABLED
	_depth_view.positional_shadow_atlas_size = 0
	_depth_view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	_depth_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_depth_view)
	_depth_cam = Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_depth_cam.environment = env
	_depth_view.add_child(_depth_cam)
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	quad.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = DEPTH
	quad.material_override = mat
	quad.layers = 1 << (DEPTH_LAYER - 1)
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_depth_cam.add_child(quad)
	_optics.set_shader_parameter("depth_map", _depth_view.get_texture())
	_optics.set_shader_parameter("has_depth", true)


func _update_depth() -> void:
	if _depth_view == null or camera == null:
		return
	if _depth_view.world_3d == null:
		_depth_view.world_3d = camera.get_world_3d()
		camera.set_cull_mask_value(DEPTH_LAYER, false)
	var size := Vector2i(get_tree().root.size) / DEPTH_SCALE
	if _depth_view.size != size:
		_depth_view.size = size.max(Vector2i(64, 36))
	_depth_cam.global_transform = camera.global_transform
	_depth_cam.fov = camera.fov
	_depth_cam.near = camera.near
	_depth_cam.far = camera.far


## Dev check: metres to whatever is at the centre of view, as the distance picture has it.
func depth_at_centre() -> float:
	if _depth_view == null:
		return -1.0
	var image := _depth_view.get_texture().get_image()
	var v := image.get_pixel(image.get_width() / 2, image.get_height() / 2).r
	return 0.25 / maxf(v, 0.0001)


## Gaussian sigma, in screen pixels, of one dioptre of defocus. A point one
## dioptre out of focus is a disc  pupil x 1 D  radians across; the blur shader
## draws a disc of radius two sigma, so sigma is a quarter of that angle,
## turned into pixels by the field of view the player normally plays at.
func px_per_diopter() -> float:
	var pupil_mm := lerpf(VisionState.PUPIL_MM, VisionState.DILATED_PUPIL_MM, state.dilation_amount())
	pupil_mm = maxf(pupil_mm, lerpf(VisionState.PUPIL_MM, VisionState.DARK_PUPIL_MM, state.dark_amount()))
	pupil_mm *= lerpf(1.0, VisionState.SQUINT_FACTOR, _squint)      # squinting is a smaller aperture
	return 0.25 * pupil_mm * 0.001 * float(get_tree().root.size.y) / deg_to_rad(Prefs.fov)


func _add_pass(mat: ShaderMaterial) -> void:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var rect := ColorRect.new()
	rect.material = mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


## The monocle is a thing on your eye, not a screen graphic: it trails quick
## head turns on a damped spring and its chain swings behind it.
func _update_lens(delta: float) -> Vector2:
	var size := Vector2(get_tree().root.size)
	if camera == null or delta <= 0.0:
		return Vector2(0.5, 0.5)
	var euler := camera.global_transform.basis.get_euler()
	var look := Vector2(euler.y, euler.x)
	var rate := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) / delta
	_last_look = look
	var target := Vector2(clampf(rate.x * 0.0045, -0.03, 0.03), clampf(rate.y * 0.0045, -0.03, 0.03))
	var chain_target := Vector2(clampf(rate.x * 0.02, -0.10, 0.10), clampf(rate.y * 0.012, -0.05, 0.05))
	# Springs stepped in small slices: a long frame (a hitch, a slow machine)
	# must not throw the glasses across the face.
	var left := minf(delta, 0.25)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		left -= dt
		_lens_velocity += ((target - _lens_offset) * 220.0 - _lens_velocity * 18.0) * dt
		_lens_offset += _lens_velocity * dt
		_chain_velocity += ((chain_target - _chain_swing) * 60.0 - _chain_velocity * 5.0) * dt
		_chain_swing += _chain_velocity * dt
	_lens_offset = _lens_offset.clamp(Vector2(-0.06, -0.06), Vector2(0.06, 0.06))
	_chain_swing = _chain_swing.clamp(Vector2(-0.2, -0.1), Vector2(0.2, 0.1))
	return Vector2(0.5 + _lens_offset.x * size.y / size.x, 0.5 + _lens_offset.y)


func _update_floaters(delta: float) -> void:
	var want := floater_count_override if floater_count_override >= 0 else int(Time.get_ticks_msec() / 1000.0 / FLOATER_EVERY_S)
	want = mini(want, FLOATER_MAX)
	while _floaters.size() < want:
		_floaters.append({"pos": Vector2(randf_range(0.1, 0.9), randf_range(0.1, 0.9)), "vel": Vector2.ZERO,
			"radius": randf_range(0.006, 0.016)})
	# They hang in the eye: a turn of the head leaves them behind for a moment,
	# then they swim back, always sinking slowly.
	var shove := -_lens_velocity * 0.6 - _lens_offset * 2.0
	var packed := PackedVector3Array()
	packed.resize(FLOATER_MAX)
	for i in _floaters.size():
		var f: Dictionary = _floaters[i]
		var vel: Vector2 = f["vel"]
		vel += (shove * (0.6 + 0.05 * i) + Vector2(sin(_clock * 0.3 + i), 0.012) * 0.02 - vel * 1.2) * delta
		var pos: Vector2 = f["pos"] + vel * delta
		pos.x = wrapf(pos.x, -0.05, 1.05)
		pos.y = wrapf(pos.y, -0.05, 1.05)
		f["vel"] = vel
		f["pos"] = pos
		packed[i] = Vector3(pos.x, pos.y, f["radius"])
	_retina.set_shader_parameter("floaters", packed)


func squint_amount() -> float:
	return _squint


func _process(delta: float) -> void:
	# Test mode (pause menu, or F10): none of the eye is drawn at all.
	for child in get_children():
		if child is ColorRect:
			child.visible = not Prefs.clear_sight
	if state == null:
		return
	_clock += delta
	if squint_target > 0.5 and not _was_squinting:
		state.blink()
	_was_squinting = squint_target > 0.5
	_squint = move_toward(_squint, squint_target, delta * 7.0)

	_update_depth()
	if _depth_check and int(_clock) != int(_clock - delta) and camera != null:
		# Dev check (--depth-check): the distance picture against a measured ray.
		var from := camera.global_position
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - camera.global_transform.basis.z * 200.0))
		print("DEPTH picture %.2f m   ray %.2f m" % [depth_at_centre(), from.distance_to(hit["position"]) if not hit.is_empty() else -1.0])
	var res_scale := float(get_tree().root.size.y) / 1080.0
	var px := px_per_diopter()
	# Dry-eye blur is not steady: each blink re-wets the cornea and vision clears
	# for a moment, then the tear film breaks up and the blur creeps back.
	var dry := VisionState.DRY_EYE_D * state.dryness()
	if dry > 0.0:
		var since_blink := fmod(_clock, 3.6)
		dry *= 0.55 + 0.45 * smoothstep(0.15, 1.6, since_blink)

	# Focus: the eye's remaining error, through the lens and beside it. The shader
	# works out the blur of each pixel from how far away it is.
	_optics.set_shader_parameter("err_in", state.error_lensed())
	_optics.set_shader_parameter("err_out", state.error_lensed() if state.aid == &"contacts" else state.error_bare())
	_optics.set_shader_parameter("accommodation", state.accommodation)
	_optics.set_shader_parameter("px_per_d", px)
	_optics.set_shader_parameter("sigma_cond", (state.cataract_diopters() + dry) * px)
	_optics.set_shader_parameter("window_radius", state.window_radius())
	_optics.set_shader_parameter("frame_style", state.GLASSES_FRAMES[state.glasses_style])
	_retina.set_shader_parameter("frame_style", state.GLASSES_FRAMES[state.glasses_style])
	var centre := _update_lens(delta)
	_optics.set_shader_parameter("window_center", centre)
	_retina.set_shader_parameter("window_center", centre)
	_retina.set_shader_parameter("lens_sway", _chain_swing)
	# One meridian at a time: a weapon's astigmatism takes over from the eye's own while it lasts.
	var hit_cyl := state.cylinder_diopters()
	_optics.set_shader_parameter("sigma_cyl", maxf(hit_cyl, state.own_cyl_diopters()) * px)
	_optics.set_shader_parameter("cyl_axis", deg_to_rad(float(state.cyl_axis_deg if hit_cyl > 0.0 else state.rx_axis)))
	var sway := Vector2(1.0 + 0.25 * sin(_clock * 0.9), 0.30 * sin(_clock * 0.6 + 1.0))
	_optics.set_shader_parameter("diplopia_px", sway * DIPLOPIA_OFFSET_PX * res_scale)
	_optics.set_shader_parameter("diplopia_mix", state.diplopia_amount())

	_retina.set_shader_parameter("desaturate", BARE_DESATURATION if state.bare_diopters() > 0.0 else 0.0)
	_retina.set_shader_parameter("window_radius", state.window_radius())
	_retina.set_shader_parameter("cracks", state.cracks())
	var bifocal: bool = state.bifocal and state.aid == &"glasses"
	_optics.set_shader_parameter("seg_add", VisionState.BIFOCAL_ADD_D if bifocal else 0.0)
	var progressive: bool = state.progressive and state.aid == &"glasses"
	if progressive:
		_optics.set_shader_parameter("seg_add", VisionState.BIFOCAL_ADD_D)
	_optics.set_shader_parameter("progressive", 1.0 if progressive else 0.0)
	_optics.set_shader_parameter("swim_sigma", px_per_diopter() * VisionState.PROGRESSIVE_SWIM_D if progressive else 0.0)
	_retina.set_shader_parameter("seg_line", 1.0 if bifocal and not progressive else 0.0)
	_retina.set_shader_parameter("patch_l", state.patch_amount(&"left"))
	_retina.set_shader_parameter("patch_r", state.patch_amount(&"right"))
	_optics.set_shader_parameter("fog_l", state.fog_amount(&"left"))
	_optics.set_shader_parameter("fog_r", state.fog_amount(&"right"))
	_optics.set_shader_parameter("fog_d", state.def(&"fog_left").magnitude)
	_retina.set_shader_parameter("macula", state.macula_amount())
	_retina.set_shader_parameter("deutan", state.colorblind_amount())
	_retina.set_shader_parameter("curtain", state.detach_amount())
	_retina.set_shader_parameter("dry_film", state.dry_film_amount())
	# Nystagmus: the whole picture slides with the eye, about a degree and a half each way.
	_retina.set_shader_parameter("gaze_shift", VisionState.nystagmus_gaze(_clock) * 0.032 * state.nystagmus_amount())
	_retina.set_shader_parameter("clock", _clock)
	_optics.set_shader_parameter("kerato", state.kerato_amount())
	_optics.set_shader_parameter("kerato_px", get_viewport().get_visible_rect().size.y / 720.0)
	_retina.set_shader_parameter("tunnel_amount", state.tunnel_amount())
	_retina.set_shader_parameter("tunnel_radius", state.tunnel_radius())
	_retina.set_shader_parameter("squint", _squint)
	_retina.set_shader_parameter("dilation", state.dilation_amount())
	_retina.set_shader_parameter("cataract", state.cataract_amount())
	_retina.set_shader_parameter("dazzle", state.dazzle_amount())
	_retina.set_shader_parameter("starburst", state.starburst_amount())
	_pink = move_toward(_pink, 1.0 if state.pink else 0.0, delta * 1.5)
	_retina.set_shader_parameter("pink", _pink)
	_update_floaters(delta)
	var burns := PackedVector3Array()
	burns.resize(6)
	var total: float = VisionState.def(&"afterimage").cap_seconds
	for i in state.burns.size():
		var b := state.burns[i]
		# Burns drift slowly, like a real afterimage sliding across the retina.
		var drift := Vector2(sin(_clock * 0.5 + i * 1.7), cos(_clock * 0.4 + i * 2.3)) * 0.012
		burns[i] = Vector3(b.x + drift.x, b.y + drift.y, b.z / total)
	_retina.set_shader_parameter("burns", burns)
