class_name WorkerOutfit
## The clothes worker bears wear: a hard hat and safety vest in one of a few
## colours, or the bear artist's beret and smock (BearSkin has the clothes
## themselves). Looks only. Must NOT change game state.

const COLORS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.75, 0.35)]


## Puts work clothes number `outfit` on `bear`.
static func crew(bear: PolarBear, outfit: int) -> void:
	bear.wear(BearSkin.Wear.CREW, COLORS[outfit % COLORS.size()])


## Puts the artist's beret and paint-spotted smock on `bear`, and a chisel in its paw.
static func artist(bear: PolarBear) -> void:
	bear.wear(BearSkin.Wear.ARTIST)
