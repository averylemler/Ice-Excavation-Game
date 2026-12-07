class_name PhysicsLayers
## Collision layer bit masks. Names match project.godot [layer_names].
## Must NOT contain logic.

const WORLD: int = 1 << 0
const ICE: int = 1 << 1
const SPECIMEN: int = 1 << 2
const INTERACTABLE: int = 1 << 3
const PLAYER: int = 1 << 4
## Coarse ice collision that players walk on (BUGS B-006). Tools aim at the
## detailed ICE layer; bodies (players) collide with ICE_WALK.
const ICE_WALK: int = 1 << 5
## Climb zones in front of ladders (Area3D). Players look for these to climb.
const LADDER: int = 1 << 6
