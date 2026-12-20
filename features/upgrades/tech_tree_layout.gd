class_name TechTreeLayout
extends RefCounted
## Pure math: where each upgrade of one category sits in the tech tree grid.
## An upgrade sits one column right of the upgrade it requires (when that one
## is in the same category); an upgrade that needs nothing, or needs an
## upgrade from another category, starts a line in column 0. Each path
## (TechCategory.branches) gets its own rows under a header row.
## Must NOT touch the scene tree or game state.

## Upgrade id -> Vector2i(column, row).
var cells: Dictionary[StringName, Vector2i] = {}
## Row -> path name, for the header rows.
var headers: Dictionary[int, String] = {}
var columns: int = 0
var rows: int = 0
## [parent id, child id] pairs to draw a line between (same category only).
var links: Array[PackedStringArray] = []

var _children: Dictionary[StringName, Array] = {}


## Lays out `defs` (one category's upgrades). `branches` = path names in
## order; upgrades with a branch not in the list go in a last, unnamed path.
static func build(defs: Array[UpgradeDefinition], branches: PackedStringArray) -> TechTreeLayout:
	var out: TechTreeLayout = TechTreeLayout.new()
	var ids: Dictionary[StringName, UpgradeDefinition] = {}
	for def: UpgradeDefinition in defs:
		ids[def.id] = def
	var sorted: Array[UpgradeDefinition] = defs.duplicate()
	sorted.sort_custom(func(a: UpgradeDefinition, b: UpgradeDefinition) -> bool:
		return a.cost < b.cost or (a.cost == b.cost and String(a.id) < String(b.id)))
	var roots: Array[UpgradeDefinition] = []
	for def: UpgradeDefinition in sorted:
		if ids.has(def.requires) and def.requires != def.id:
			if not out._children.has(def.requires):
				out._children[def.requires] = []
			out._children[def.requires].append(def)
			out.links.append(PackedStringArray([String(def.requires), String(def.id)]))
		else:
			roots.append(def)
	var paths: PackedStringArray = branches.duplicate()
	paths.append("")
	for path: String in paths:
		var first: bool = true
		for root: UpgradeDefinition in roots:
			var in_path: bool = root.branch == path if path != "" else not branches.has(root.branch)
			if not in_path:
				continue
			if first and path != "":
				out.headers[out.rows] = path
				out.rows += 1
			first = false
			out._place(root, 0)
	return out


## Top-left corner (px) of the card in `cell`, with `config` sizes.
func card_position(cell: Vector2i, config: TechTreeConfig) -> Vector2:
	var y: float = 0.0
	for row: int in range(cell.y):
		y += config.header_height if headers.has(row) else config.card_size.y + config.row_gap
	return Vector2(cell.x * (config.card_size.x + config.column_gap), y)


## Size (px) of the whole tree.
func pixel_size(config: TechTreeConfig) -> Vector2:
	return Vector2(columns * (config.card_size.x + config.column_gap) - config.column_gap,
			card_position(Vector2i(0, rows), config).y)


# Depth-first: a leaf takes the next free row, a parent sits level with its
# first child. Returns the row used.
func _place(def: UpgradeDefinition, column: int) -> int:
	columns = maxi(columns, column + 1)
	var kids: Array = _children.get(def.id, [])
	var row: int = -1
	if kids.is_empty():
		row = rows
		rows += 1
	for kid: UpgradeDefinition in kids:
		var kid_row: int = _place(kid, column + 1)
		if row < 0:
			row = kid_row
	cells[def.id] = Vector2i(column, row)
	return row
