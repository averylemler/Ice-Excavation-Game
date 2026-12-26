extends SubViewport
## A small photo studio with the game's own light: the sky, fog, sun and
## picture effects of levels/pit_site.tscn and the first expedition site, at
## noon, dusk or night (DayNightLook), on a patch of snow. At night one of the
## camp's lanterns hangs beside the camera.
## Needs a display (not --headless). Dev tool. Must NOT change game state.

const SITE_PATH: String = "res://data/expedition/sites/frostmere_basin.tres"
const CLOCK_PATH: String = "res://data/daynight/day_night_config.tres"
## Time of day -> darkness (0 day .. 1 night) and how far the sun has crossed.
const TIMES: Dictionary[String, Vector2] = {"day": Vector2(0.0, 0.35), "dusk": Vector2(0.35, 0.97), "night": Vector2(1.0, 1.0)}
## View -> direction the camera looks from (the model faces +z).
const VIEWS: Dictionary[String, Vector3] = {"front": Vector3(0.62, 0.42, 1.0), "back": Vector3(-0.8, 0.5, -1.0)}
## Where the lantern hangs at night, for a camera 1 m from the model.
const LANTERN_SPOT: Vector3 = Vector3(-0.35, 0.25, -0.15)
const FOV: float = 32.0
const MARGIN: float = 1.08

var _camera: Camera3D = Camera3D.new()
var _sun: DirectionalLight3D = DirectionalLight3D.new()
var _lantern: OmniLight3D = OmniLight3D.new()
var _world: WorldEnvironment = WorldEnvironment.new()
var _snow: MeshInstance3D = MeshInstance3D.new()
var _ground: DayNightLook.Ground = DayNightLook.Ground.new()


## Builds the studio. Call once, before adding it to the tree.
func setup(picture: Vector2i) -> void:
	size = picture
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = Viewport.MSAA_4X
	var state: SceneState = (load("res://levels/pit_site.tscn") as PackedScene).get_state()
	for i: int in state.get_node_count():
		var node: Node = _world if state.get_node_name(i) == &"Environment" else _sun if state.get_node_name(i) == &"Sun" else null
		if node == null:
			continue
		for p: int in state.get_node_property_count(i):
			node.set(state.get_node_property_name(i, p), state.get_node_property_value(i, p))
	var sky: ProceduralSkyMaterial = _world.environment.sky.sky_material as ProceduralSkyMaterial
	_ground.bottom = sky.ground_bottom_color
	_ground.horizon = sky.ground_horizon_color
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	_snow.mesh = plane
	var snow: StandardMaterial3D = StandardMaterial3D.new()
	snow.albedo_color = Color(0.93, 0.95, 0.99)
	snow.roughness = 0.85
	_snow.material_override = snow
	_camera.fov = FOV
	for node: Node in [_world, _sun, _snow, _camera]:
		add_child(node)
	_lantern.light_color = (load(CLOCK_PATH) as DayNightConfig).lantern_color
	_lantern.light_energy = (load(CLOCK_PATH) as DayNightConfig).lantern_energy
	_camera.add_child(_lantern)


## Sets the light for "day", "dusk" or "night".
func set_time(time: String) -> void:
	var at: Vector2 = TIMES[time]
	DayNightLook.apply(load(SITE_PATH) as ExpeditionSite, load(CLOCK_PATH) as DayNightConfig, at.x, at.y,
			_world.environment, _sun, _ground, null)
	_lantern.visible = time == "night"


## Points the camera so a model with these `bounds` fills the picture.
func frame(bounds: AABB, view: String) -> void:
	var middle: Vector3 = bounds.get_center()
	var toward: Vector3 = VIEWS[view].normalized()
	var turn: Basis = Basis.looking_at(-toward)
	var tall: float = tan(deg_to_rad(FOV * 0.5))
	var wide: float = tall * size.x / size.y
	var away: float = 0.0
	for i: int in 8:  # far enough that every corner of the box is in the picture
		var corner: Vector3 = (bounds.get_endpoint(i) - middle) * turn
		away = maxf(away, corner.z + maxf(absf(corner.x) / wide, absf(corner.y) / tall) * MARGIN)
	_camera.global_position = middle + toward * away
	_camera.look_at(middle)
	_camera.near = maxf(away * 0.02, 0.005)
	_camera.far = away * 40.0
	_lantern.position = LANTERN_SPOT * away
	_lantern.omni_range = away * 2.5
	_snow.position = Vector3(middle.x, bounds.position.y - 0.001 * away, middle.z)
	_snow.scale = Vector3.ONE * away * 30.0
	_sun.directional_shadow_max_distance = away * 3.0  # sharp shadows for a toothpick and a cathedral


## The picture as it is after a few drawn frames (light settles).
func photo(tree: SceneTree, wait: int) -> Image:
	for i: int in wait:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	return get_texture().get_image()
