class_name PitConfig
extends Resource
## Tunable numbers for the open pit. Edit data/pit/pit_config.tres.
## Pit space: the pit's bottom corner is (0,0,0); x and z go across, y goes
## up to the original ice surface at depth() metres.

## Width (x) and length (z) of the diggable area in metres.
@export var size_xz: Vector2 = Vector2(30.0, 30.0)
## Layers from the surface down. Their thicknesses add up to the pit depth.
## Below the last one is the chamber cave (PitChamber) holding the final find.
@export var layers: Array[PitLayer] = []
## Ice grid cell size in metres. Smaller = finer chips but more memory.
@export var cell_size: float = 0.06
## Cells per chunk edge (each chunk is meshed on its own).
@export var chunk_cells: int = 16
## Rows of air grid points kept above the surface.
@export var air_cells_above: int = 3
## Buried ice pockets (a find's hollow that nobody has dug to yet) are only
## drawn within this distance (m) of the camera. Seen through more ice than
## this they are lost in the dark blue anyway, and drawing all of them at
## once made the game lag deep in the pit (BUGS B-018).
@export var buried_ice_draw_distance: float = 12.0
## Dug map (PitDugMap, Avery: "I would still like to be able to see the ice
## I've dug"): grid cells per map column (4 x 0.06 = 0.24 m), and how often
## (per second) a dig updates it for the ice shader.
@export var dug_map_cells: int = 4
@export var dug_map_updates_per_second: float = 6.0
## Time per frame for working the map out (ms), so a new pit doesn't freeze.
@export var dug_map_ms_per_frame: float = 3.0
## Sealed pockets (PitAirMap, BUGS B-033): air is joined into pockets in
## blocks this many grid cells wide (must divide chunk_cells), and a dig
## updates which chunks can be seen at most this often (per second).
@export var air_block_cells: int = 4
@export var air_map_updates_per_second: float = 4.0

@export_group("Rim")
## The pit is an irregular circle inside size_xz (PitOutline): its widest
## radius (m), and how much three sine waves pull the rim in.
@export var outline_radius: float = 14.5
@export var outline_wobble: Vector3 = Vector3(0.05, 0.035, 0.02)
## The pit widens as it goes down (Avery: room for bigger finds deeper): at
## the bottom the rim is this much wider (0.5 = 50 % wider than at the top).
@export var outline_widen: float = 0.5
## Grid rows of air left under the ice inside the rim (plus half a cell, so the
## ice's underside sits mid-cell). Dig through the last ice and you drop into the chamber.
@export var floor_gap_cells: int = 2

@export_group("Chamber")
## The cave under the pit (PitChamber): the final find stands on its floor at
## its block_size times final_find_scale ("near life-size").
@export var final_find_scale: float = 0.8
## Room (m) between the final find and the chamber's wall, and above its top.
@export var chamber_margin: float = 6.0
@export var chamber_headroom: float = 8.0
## Falling into the chamber is slowed to this speed (m/s), so the drop is safe
## and you get a look at the find on the way down.
@export var chamber_fall_speed: float = 8.0
## Brightness of the chamber's lamps (no shadows, cheap).
@export var chamber_light_energy: float = 2.0

@export_group("Sizes")
## Sizes a new pit can have (Small, Standard, Large). use_size() copies one
## into size_xz / outline_radius / camp_center above.
@export var sizes: Array[PitSize] = []
## Size of a new solo pit, and of every co-op pit (Avery: co-op is always Large).
@export var default_size: int = 1
@export var coop_size: int = 2

@export_group("Camp island")
## Centre of the camp deck (x, z) in pit space.
@export var camp_center: Vector2 = Vector2(15.0, 15.0)
## Deck size (x, z) in metres. Nobody can dig the deck; ice under it can be dug.
@export var camp_size: Vector2 = Vector2(11.0, 11.0)
## How high the deck sits above the ice surface.
@export var deck_height: float = 0.3
## A boardwalk leaves the deck in this direction (degrees, 0 = +x, 90 = +z)
## to the museum past the rim; no mound is raised within walkway_clearance (m)
## of it.
@export var walkway_degrees: float = 250.0
@export var walkway_clearance: float = 2.0
## Posts holding up the deck, one under each corner, reaching down to bedrock.
@export var post_radius: float = 0.3
@export var post_inset: float = 0.6

@export_group("Mounds")
## Raised mounds of ice on the surface, each holding one small starter find.
@export var mound_count: int = 3
## Distance (min, max) in metres from the camp centre to a mound's centre.
@export var mound_distance: Vector2 = Vector2(6.0, 12.0)
## Mound radius across (min, max) and height above the surface (min, max).
@export var mound_radius: Vector2 = Vector2(2.2, 3.2)
@export var mound_height: Vector2 = Vector2(1.0, 1.4)
## Clear space (m) kept between mounds and the camp deck.
@export var mound_camp_gap: float = 1.5
## Small finds that can be in a mound (one each).
@export var mound_find_pool: Array[SpecimenDefinition] = []
## Finds buried in the layers stay this far (m) from a mound's box, so
## every find you see near a mound is the one inside it (Avery).
@export var mound_clearance: float = 2.0

@export_group("Finds")
## Ice this close (m) to a find can be cut by any tool, so careful work with
## small tools still works in hard layers.
@export var find_soft_margin: float = 0.35
## Minimum gap (m) between a find's box and the walls, the layer edges,
## the camp and other finds.
@export var find_gap: float = 0.4
## Each find reserves its level-mode block size times this (the level blocks
## have extra ice around the find that the pit doesn't need).
@export var find_box_scale: float = 0.8
## Tries per find to find a free spot before giving up on it.
@export var placement_tries: int = 60
## Finds of one layer keep at least this share of their layer's find_spacing
## apart (across), so they spread out instead of bunching up.
@export var find_spread: float = 0.6
## Giant final finds: each pit has one in its chamber, picked by the
## expedition (ExpeditionService), or by the seed when there is none.
@export var final_finds: Array[SpecimenDefinition] = []

@export_group("Expeditions")
## Avery: every kind of find should be collected after 2 to 3 expeditions.
## Each layer gets at least its pool / this many spots, and kinds not yet
## collected are buried first (PitFindPlan).
@export var expeditions_to_find_all: int = 2
## Most of the kinds (share of each layer's pool, and of all kinds) one pit
## may hold, so one playthrough never has every find.
@export_range(0.1, 1.0) var max_kind_share: float = 0.6

## Index into sizes of the pit being dug (set by use_size, not saved here).
var size_index: int = 1


## Switches the shared config to sizes[index]: grid size, rim radius and camp
## centre (the camp is always in the middle). PitService calls this for every
## pit start, before anything is placed or built.
func use_size(index: int) -> void:
	if sizes.is_empty():
		return
	size_index = clampi(index, 0, sizes.size() - 1)
	var size: PitSize = sizes[size_index]
	size_xz = size.size_xz
	outline_radius = size.outline_radius
	camp_center = size_xz * 0.5


## Pit-space height of the ice's underside (the chamber's ceiling).
func floor_y() -> float:
	return (floor_gap_cells + 0.5) * cell_size


## Rim scale at pit-space height y: 1 at the surface, 1 + outline_widen at the bottom.
func rim_scale(y: float) -> float:
	var total: float = depth()
	if total <= 0.0:
		return 1.0
	return 1.0 + outline_widen * clampf((total - y) / total, 0.0, 1.0)


## Total depth of all layers in metres.
func depth() -> float:
	var total: float = 0.0
	for layer: PitLayer in layers:
		total += layer.thickness
	return total


## Index of the layer at pit-space height y (0 = top). Below the last layer
## returns the last layer; above the surface returns 0.
func layer_index_at(y: float) -> int:
	var top: float = depth()
	for i: int in layers.size():
		top -= layers[i].thickness
		if y >= top:
			return i
	return layers.size() - 1


## Pit-space height of the top of layer `index`.
func layer_top(index: int) -> float:
	var top: float = depth()
	for i: int in index:
		top -= layers[i].thickness
	return top


## The deck's footprint in pit space (x, z).
func camp_rect() -> Rect2:
	return Rect2(camp_center - camp_size * 0.5, camp_size)


## Post positions (x, z) in pit space.
func post_positions() -> PackedVector2Array:
	var r: Rect2 = camp_rect().grow(-post_inset)
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
