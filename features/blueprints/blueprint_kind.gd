class_name BlueprintKind
extends RefCounted
## What one kind of blueprint is (a Hopper, a belt, ...): its name, the ice
## and money it costs, how many there may be, where it may go, and what is
## built when it is full. Registered with BlueprintService by the system
## that owns the thing (PitSiteAutomation for machines). The numbers come
## from that system's config. Must NOT hold game state.

## Short id, e.g. &"hopper".
var id: StringName = &""
## Shown on signs and in messages, e.g. "Hopper".
var title: String = ""
## True for a run from a to b (a belt): priced and filled per metre.
var is_run: bool = false
## Litres of ice that build one (per metre if is_run).
var litres: float = 0.0
## Price of the first one; each one after costs price_step more (machines).
var first_price: int = 0
var price_step: int = 0
## Dollars per metre (runs).
var price_per_metre: float = 0.0
## Most there may be, built and blueprints together.
var max_count: int = 99
## () -> bool: the team may build this (it bought the upgrade).
var unlocked: Callable = func() -> bool: return true
## Why it can't be built yet, when unlocked says no.
var locked_text: String = "Buy it in the tool shop first."
## () -> int: how many are built already (they count toward the price).
var built_count: Callable = func() -> int: return 0
## (a: Vector3, b: Vector3) -> String: why it can't go there, or "" (every PC).
var refusal: Callable = func(_a: Vector3, _b: Vector3) -> String: return ""
## HOST ONLY (a: Vector3, b: Vector3, yaw: float) -> void: build the real thing.
var build: Callable = Callable()
## (a: Vector3, b: Vector3) -> Node3D: the finished look, origin where it
## stands (runs: placed at a, pointing at b). Used by BlueprintView.
var model: Callable = Callable()
## Size of its box for aiming (machines; runs use their length).
var size: Vector3 = Vector3.ONE
