class_name DayNightLook
## Works out the light for a time of day: the expedition site's own sky, fog
## and sun by day, a low orange sun and a warm horizon at dusk and dawn, a
## dark blue sky and a dim moon at night. Pure view helper: changes no game
## state. Used by DayNightView.

## The original sky ground colours (kept by DayNightView, the site doesn't set them).
class Ground:
	var bottom: Color = Color.WHITE
	var horizon: Color = Color.WHITE


## Applies the light for `darkness` (0 day .. 1 night) and `sun_progress`
## (0 sunrise .. 1 sunset) of `site` to the environment, sun and ice material.
static func apply(site: ExpeditionSite, config: DayNightConfig, darkness: float, sun_progress: float,
		environment: Environment, sun: DirectionalLight3D, ground: Ground, ice_material: ShaderMaterial) -> void:
	if site == null or config == null:
		return
	var d: float = clampf(darkness, 0.0, 1.0)
	var arc: float = sin(PI * clampf(sun_progress, 0.0, 1.0))  # 0 at the horizon, 1 at noon
	var low: float = pow(1.0 - arc, 3.0)  # 1 near sunrise and sunset
	var twilight: float = 1.0 - absf(d - 0.5) * 2.0  # 1 at the sunrise / sunset moment
	var glow: float = clampf(maxf(twilight, low * (1.0 - d)), 0.0, 1.0)
	_apply_sun(site, config, d, sun_progress, arc, low, sun)
	var sky: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial \
			if environment.sky != null else null
	if sky != null:
		sky.sky_top_color = site.sky_top.lerp(config.night_sky_top, d)
		sky.sky_horizon_color = site.sky_horizon.lerp(config.night_sky_horizon, d) \
				.lerp(config.twilight_horizon, glow * 0.75)
		sky.ground_horizon_color = ground.horizon.lerp(config.night_sky_horizon, d) \
				.lerp(config.twilight_horizon, glow * 0.4)
		sky.ground_bottom_color = ground.bottom.lerp(config.night_ground, d)
	environment.fog_light_color = site.fog_color.lerp(config.night_fog, d).lerp(config.twilight_horizon, glow * 0.35)
	if ice_material != null:
		ice_material.set_shader_parameter(&"sky_light", lerpf(1.0, config.night_ice_glow, d))


# By day the sun crosses the sky (swinging around the site's sun direction,
# as high as the site's sun at noon); at night the moon stands opposite.
# The light fades out before it swaps from sun to moon, so nothing jumps.
static func _apply_sun(site: ExpeditionSite, config: DayNightConfig, d: float, progress: float, arc: float,
		low: float, sun: DirectionalLight3D) -> void:
	if d < 0.5:
		var noon: float = maxf(-site.sun_pitch_degrees, config.sun_low_height + 4.0)
		var height: float = lerpf(config.sun_low_height, noon, arc)
		var yaw: float = site.sun_yaw_degrees + lerpf(-config.sun_swing_degrees, config.sun_swing_degrees, progress)
		sun.rotation_degrees = Vector3(-height, yaw, 0.0)
		sun.light_color = site.sun_color.lerp(config.low_sun_color, low)
		sun.light_energy = site.sun_energy * (1.0 - d * 2.0)
	else:
		sun.rotation_degrees = Vector3(-config.moon_height, site.sun_yaw_degrees + 180.0, 0.0)
		sun.light_color = config.moon_color
		sun.light_energy = config.moon_energy * (d - 0.5) * 2.0
