class_name EnvironmentSky
extends RefCounted
## Sky, fog, sun and northern lights of an environment, or the light inside
## its lost city. Must NOT change the game's day and night cycle.

const AURORA: Shader = preload("res://features/environments/aurora.gdshader")
const NEUTRAL: Color = Color(0.72, 0.76, 0.84)


## Open-air sky and fog.
static func outdoors(look: EnvironmentLook) -> Environment:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = look.sky_top
	sky_mat.sky_horizon_color = look.sky_horizon
	sky_mat.ground_horizon_color = look.sky_horizon
	sky_mat.ground_bottom_color = look.sky_horizon.darkened(0.3)
	sky_mat.sky_curve = 0.18
	var env: Environment = _base()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = NEUTRAL
	env.ambient_light_sky_contribution = 0.35  # so rock, wood and ice keep their own colours
	env.ambient_light_energy = look.ambient_energy
	env.fog_enabled = true
	env.fog_light_color = look.fog_color
	env.fog_density = look.fog_density
	env.fog_sky_affect = 0.0
	return env


## The dim, coloured air of the lost city's cavern; darker while it is abandoned.
static func cavern(look: EnvironmentLook, lit: bool = true) -> Environment:
	var env: Environment = _base()
	env.background_mode = Environment.BG_COLOR
	env.background_color = look.cave_fog
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = look.layer_colors[2].lerp(NEUTRAL, 0.7)
	env.ambient_light_energy = 0.42 if lit else 0.27
	env.fog_enabled = true
	env.fog_light_color = look.cave_fog
	env.fog_density = 0.0038
	return env


## The sun, or the moon at the darker sites.
static func sun(look: EnvironmentLook) -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(look.sun_pitch_degrees, look.sun_yaw_degrees, 0.0)
	light.light_color = look.sun_color
	light.light_energy = look.sun_energy
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 220.0
	return light


## Three waving curtains of northern lights, `distance` metres away.
static func aurora(distance: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Aurora"
	for i: int in 3:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k: int in 121:
			var t: float = k / 120.0
			var a: float = lerpf(-1.5, 1.5, t) + i * 0.35
			var r: float = distance * (1.0 + 0.12 * sin(t * 13.0 + i * 2.0) + 0.12 * i)
			var foot: Vector3 = Vector3(sin(a) * r, distance * (0.3 + 0.05 * sin(t * 9.0 + i)), -cos(a) * r)
			for v: int in 2:
				st.set_uv(Vector2(t * 6.0 + i, v))
				st.set_color(Color(1, 1, 1, smoothstep(0.0, 0.2, minf(t, 1.0 - t))))
				st.add_vertex(foot + Vector3.UP * v * distance * 0.42)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = AURORA
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = st.commit()
		view.material_override = mat
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)
	return root


static func _base() -> Environment:
	var env: Environment = Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	return env
