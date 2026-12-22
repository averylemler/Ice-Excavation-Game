# Player

First-person body: movement, mouse look, "Press E" interaction, spawning. Section 6.7.

| File | Job |
|---|---|
| `player.tscn` | The player scene (body, head, camera, interactor, tool) |
| `player_controller.gd` (+ `data/player_config.tres`) | Walk, sprint, crouch (Ctrl), jump, look, noclip |
| `ice_mover.gd` | Moves the body where ice is close, cheaply (BUGS B-052) |
| `ledge_climber.gd` | Finds the step or ledge in front of the player to climb |
| `interactor.gd` | Finds the Interactable under the crosshair, calls `interact()` on E |
| `player_spawner.gd` | One player per peer (single-player: just you) |
| `player_cheats.gd` | `noclip`, `give_tool <id>` |

Interactable objects use `core/interactable.gd`.
