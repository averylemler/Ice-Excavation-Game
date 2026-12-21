class_name IceBlockSettler
## Drops a loose ice block straight down onto the pit's ice or another
## block, whole grid cells at a time (so it stays on the pit's grid). Split
## out of IceBlockService (file size). Pure data, same on every PC.
## Must NOT add, remove or split blocks.


## Moves `block` down as far as it can fall (at most max_drop cells) past
## the pit's ice and `all` other blocks. Returns true if it moved.
static func settle(block: IceBlock, all: Array, terrain: PitTerrain, max_drop: int) -> bool:
	var cell: float = block.grid.cell_size
	var g: IceBlockGrid = block.grid
	var bottoms: PackedVector3Array = PackedVector3Array()  # lowest ice point of each column
	for z: int in g.points.z:
		for x: int in g.points.x:
			for y: int in g.points.y:
				if g.values[g.index(x, y, z)] < 0.0:
					bottoms.append(g.point_position(x, y, z))
					break
	if bottoms.is_empty():
		return false
	var others: Array[IceBlock] = []
	var box: AABB = block.bounds()
	for other: IceBlock in all:
		var o: AABB = other.bounds()
		if other != block and o.position.y < box.end.y and o.position.x <= box.end.x and o.end.x >= box.position.x \
				and o.position.z <= box.end.z and o.end.z >= box.position.z:
			others.append(other)
	var drop: int = 0
	while drop < max_drop:
		if _blocked(bottoms, Vector3.DOWN * cell * (drop + 1), others, terrain):
			break
		drop += 1
	if drop == 0:
		return false
	g.origin += Vector3.DOWN * cell * drop
	return true


# True if any of the block's bottom points, moved by `down`, hits ice or a block.
static func _blocked(bottoms: PackedVector3Array, down: Vector3, others: Array[IceBlock], terrain: PitTerrain) -> bool:
	for p: Vector3 in bottoms:
		var q: Vector3 = p + down
		if q.y < 0.0 or terrain.sample(q) < 0.0:
			return true
		for other: IceBlock in others:
			if other.solid_at(q):
				return true
	return false
