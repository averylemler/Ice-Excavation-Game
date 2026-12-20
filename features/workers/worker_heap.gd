class_name WorkerHeap
extends RefCounted
## A binary min-heap of path nodes by cost, for WorkerPaths' A* search.
## Must NOT change game state.

var _items: Array[Array] = []  # [cost, node]


## True if nothing is left.
func is_empty() -> bool:
	return _items.is_empty()


## Adds `node` with cost `f`.
func push(f: float, node: Vector3i) -> void:
	_items.append([f, node])
	var i: int = _items.size() - 1
	while i > 0:
		var parent: int = (i - 1) / 2
		if (_items[parent][0] as float) <= f:
			break
		var swap: Array = _items[parent]
		_items[parent] = _items[i]
		_items[i] = swap
		i = parent


## Takes out the node with the lowest cost.
func pop() -> Vector3i:
	var top: Vector3i = _items[0][1]
	var last: Array = _items.pop_back()
	if _items.is_empty():
		return top
	_items[0] = last
	var i: int = 0
	while true:
		var small: int = i
		for child: int in [i * 2 + 1, i * 2 + 2]:
			if child < _items.size() and (_items[child][0] as float) < (_items[small][0] as float):
				small = child
		if small == i:
			break
		var swap: Array = _items[small]
		_items[small] = _items[i]
		_items[i] = swap
		i = small
	return top
