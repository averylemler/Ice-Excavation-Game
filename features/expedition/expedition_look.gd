class_name ExpeditionLook
## Gives the level the look of an expedition's site: sky colours, fog colour
## and the sun (direction, colour, brightness). Graphics quality (shadows,
## glow) stays with GameSettings. Pure view helper: changes no game state.


## Applies `site` to the level's environment and sun.
static func apply(site: ExpeditionSite, environment: Environment, sun: DirectionalLight3D) -> void:
	if site == null:
		return
	var sky: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial \
			if environment.sky != null else null
	if sky != null:
		sky.sky_top_color = site.sky_top
		sky.sky_horizon_color = site.sky_horizon
	environment.fog_light_color = site.fog_color
	sun.rotation_degrees = Vector3(site.sun_pitch_degrees, site.sun_yaw_degrees, 0.0)
	sun.light_color = site.sun_color
	sun.light_energy = site.sun_energy
