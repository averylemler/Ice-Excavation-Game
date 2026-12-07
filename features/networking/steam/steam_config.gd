class_name SteamConfig
extends Resource
## Steam settings in one place (data/steam_config.tres). Swap app_id for the
## game's real Steam App ID once Avery joins Steamworks.

## Steam App ID. 480 is Valve's free test app "Spacewar".
@export var app_id: int = 480
## Players per lobby, including the host.
@export_range(2, 8) var max_players: int = 4
## Steam lobby type: 0 private (invite only), 1 friends only, 2 public.
@export_range(0, 2) var lobby_type: int = 1
## Tag written into our lobbies so a friend's lobby from another game made with
## the shared test App ID is never offered as ours.
@export var game_tag: String = "permafrost_dig"
