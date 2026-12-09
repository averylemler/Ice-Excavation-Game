class_name ExpeditionConfig
extends Resource
## Tunable data for expeditions: the sites, in the order they are visited
## (it wraps around after the last). Edit data/expedition/expedition_config.tres.
## Must NOT contain logic.

## Sites in visiting order. Expedition 1 is the first one.
@export var sites: Array[ExpeditionSite] = []
## Seconds the "Expedition N: <site>" banner stays up when one starts.
@export var banner_seconds: float = 6.0
