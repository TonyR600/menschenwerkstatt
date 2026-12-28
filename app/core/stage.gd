extends Node3D
## Light and backdrop for the preview: soft studio, overcast day, sun, evening.

var env := Environment.new()
var cam_attr := CameraAttributesPractical.new()
var lights: Array[Light3D] = []
var floor_mesh: MeshInstance3D


func _init() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	floor_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mesh.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://core/floor.gdshader")
	floor_mesh.material_override = m
	add_child(floor_mesh)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.12
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssil_enabled = false
	env.glow_enabled = false
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08


## One quarter of the shadow picture for every lamp instead of a sixteenth.
func sharp_shadows(vp: Viewport, size := 4096) -> void:
	vp.positional_shadow_atlas_size = size
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1


## The light goes along with the person.
func follow(at: Vector3) -> void:
	for l in lights:
		if l is SpotLight3D:
			l.position = l.get_meta("at") + Vector3(at.x, 0, at.z)
	floor_mesh.material_override.set_shader_parameter("middle", Vector2(at.x, at.z))


func set_mood(n: String) -> void:
	for l in lights:
		l.queue_free()
	lights.clear()
	env.background_mode = Environment.BG_COLOR
	floor_mesh.material_override.set_shader_parameter("far", 40.0 if n in ["sun", "overcast"] else 4.5)
	floor_mesh.material_override.set_shader_parameter("color", Vector3.ONE * (0.2 if n in ["sun", "overcast"] else 0.075))
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://core/studio_sky.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	match n:
		"sun":
			env.background_mode = Environment.BG_SKY
			sm.set_shader_parameter("outdoor", 1.0)
			env.ambient_light_energy = 1.0
			_sun(Vector3(-38, 48, 0), 3.2, Color(1.0, 0.94, 0.86))
		"overcast":
			env.background_mode = Environment.BG_SKY
			sm.set_shader_parameter("outdoor", 1.0)
			sm.set_shader_parameter("grey", 1.0)
			env.ambient_light_energy = 1.25
			_sun(Vector3(-60, 30, 0), 0.7, Color(0.95, 0.97, 1.0))
			lights[-1].light_angular_distance = 7.0      # clouds: no sharp shadows
		"evening":
			env.background_color = Color(0.03, 0.035, 0.05)
			env.ambient_light_energy = 0.25
			_spot(Vector3(1.6, 2.1, 1.6), 3.5, Color(1.0, 0.72, 0.45), 0.25)
			_spot(Vector3(-2.0, 2.3, -1.2), 4.0, Color(0.45, 0.62, 1.0), 0.3)
		_:
			env.background_color = Color(0.17, 0.18, 0.195)
			env.ambient_light_energy = 0.42
			_spot(Vector3(2.9, 2.75, 1.25), 4.7, Color(1.0, 0.965, 0.92), 0.35)
			_spot(Vector3(-2.6, 1.7, 1.8), 1.1, Color(0.90, 0.95, 1.0), 0.6)
			_spot(Vector3(-1.5, 2.6, -2.3), 6.0, Color(0.92, 0.96, 1.0), 0.3)
			_spot(Vector3(2.3, 2.4, -1.9), 3.0, Color(1.0, 0.95, 0.88), 0.3)


func _sun(rot: Vector3, e: float, c: Color) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_energy = e
	l.light_color = c
	l.light_angular_distance = 0.8
	l.shadow_enabled = true
	l.shadow_bias = 0.02
	l.shadow_normal_bias = 0.6
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 8.0
	add_child(l)
	lights.append(l)


func _spot(at: Vector3, e: float, c: Color, size: float) -> void:
	var l := SpotLight3D.new()
	l.position = at
	l.set_meta("at", at)
	l.spot_range = 9.0
	l.spot_angle = 32.0
	l.light_energy = e
	l.light_color = c
	l.light_size = size
	l.light_specular = 0.6
	l.shadow_enabled = true
	l.shadow_bias = 0.012
	l.shadow_normal_bias = 0.4
	l.shadow_blur = 1.2
	add_child(l)
	l.look_at_from_position(at, Vector3(0, 1.25, 0))
	lights.append(l)
