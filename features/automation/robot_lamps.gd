class_name RobotLamps
extends Node3D
## Robot Floodlights (Avery: visible upgrades): once the team owns them, each
## Ice Robot's tripod at the top of its bore carries a floodlight pointing
## down the bore, which glows after dark. Rebuilt when robots change or the
## upgrade is bought (or loaded from a save).
## READ-ONLY view: reads RobotService; changes no game state.

const LAMP_COLOR: Color = Color(0.9, 0.95, 1.0)

var _robots: RobotService = null
var _terrain: PitTerrain = null
var _lights: Array[SpotLight3D] = []
var _wait: float = 0.0


## Follows the robots. Called once by the level.
func bind(robots: RobotService, terrain: PitTerrain, upgrades: UpgradeService) -> void:
	name = "RobotLamps"
	_robots = robots
	_terrain = terrain
	robots.robots_changed.connect(_rebuild)
	upgrades.stats_changed.connect(_rebuild)
	_rebuild()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var dark: float = GameSession.day_night.darkness() if GameSession.day_night != null else 0.0
	for light: SpotLight3D in _lights:
		light.light_energy = 3.0 * dark
		light.visible = dark > 0.02


func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	_lights.clear()
	if GameSession.upgrades == null or not GameSession.upgrades.is_owned(_robots.config.floodlight_upgrade):
		return
	for i: int in _robots.robots.size():
		var spot: Vector2 = _robots.robots[i]["spot"]
		var lamp: Node3D = Node3D.new()
		lamp.position = _terrain.to_global(Vector3(spot.x, _terrain.surface_y(), spot.y)) + Vector3(0.6, 2.2, 0.0)
		add_child(lamp)
		ShapeKit.box(lamp, Vector3(0.36, 0.26, 0.3), ShapeKit.mat(Color(0.2, 0.2, 0.22), 0.4), Vector3.ZERO)
		ShapeKit.box(lamp, Vector3(0.3, 0.2, 0.02), ShapeKit.mat(LAMP_COLOR, 0.2, 3.0), Vector3(0.0, -0.13, 0.0)).rotation.x = PI * 0.5
		var light: SpotLight3D = SpotLight3D.new()
		light.rotation.x = -PI * 0.5  # straight down the bore
		light.spot_range = 30.0
		light.spot_angle = 30.0
		light.light_color = LAMP_COLOR
		lamp.add_child(light)
		_lights.append(light)
	_wait = 0.0
