class_name GuideConfig
extends Resource
## Tunable numbers for the guide: how the bear leads, how long hints stay.
## Edit data/guide/guide_config.tres. Must NOT contain logic.

@export_group("Goals")
## How often (s) the next goal is worked out.
@export var refresh_seconds: float = 0.25
## How long (s) "Done!" stays on the card before the next goal.
@export var done_seconds: float = 2.4
## You have met the bear, or reached a goal's spot, within this distance (m).
@export var near: float = 4.0
## The arrow over a spot hides when you are this close (m).
@export var marker_hides_within: float = 3.0
## The tent goal shows from this long (s) before sunset.
@export var night_warning_seconds: float = 90.0

@export_group("Bear")
@export var bear_speed: float = 2.4
## It waits and waves when you are further behind than this (m).
@export var lead_distance: float = 8.0
## How far in front of a new player it stands (m), how long (s) it talks before
## it walks off, and how far beside a spot it leads to it stands (m).
@export var greet_distance: float = 2.8
@export var greet_seconds: float = 4.0
@export var beside: float = 2.0
## Where it stands at its stand while it leads: this far to the side and in front (m).
@export var counter_side: float = 2.3
@export var counter_front: float = 1.5
## Height (m) of its speech sign.
@export var speech_height: float = 2.35
## Grid (m) for its way over the ice, how deep a hole it walks around, and
## how high a mound it walks around.
@export var path_cell: float = 0.75
@export var hole_depth: float = 0.35
@export var mound_height: float = 0.2

@export_group("Hints")
## Seconds a hint stays: a base plus this much per letter.
@export var hint_seconds: float = 6.0
@export var hint_seconds_per_letter: float = 0.05
## Pause (s) between two hints.
@export var hint_gap: float = 1.5
## Shown once: how deep a hole gets the ladder hint, and depth and warmth
## (share of full) that count as dark and cold (m, m, 0..1).
@export var hole_hint_depth: float = 1.3
@export var dark_hint_depth: float = 5.0
@export var cold_hint_share: float = 0.7
