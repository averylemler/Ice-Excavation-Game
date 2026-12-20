class_name AutomationWork
## Whether a machine may work right now at a spot (Avery: at night machines
## and operator bears only work with a light nearby). The rule is set by the
## level (it is GameSession.lights.works_at_night once lampposts exist);
## machines ask works(spot) at the top of their production tick and skip
## the tick when it answers false. Default: always works.
## Must NOT hold game state or know which system decides the rule.

static var _rule: Callable = Callable()


## Sets the rule: a Callable taking a Vector3 (world position) and returning bool.
## Pass Callable() to go back to "always works".
static func set_rule(rule: Callable) -> void:
	_rule = rule


## True if a machine at `spot` (world position) may work now.
static func works(spot: Vector3) -> bool:
	if not _rule.is_valid():
		return true
	var ok: bool = _rule.call(spot)
	return ok
