# Rumors (letters)

Letters that arrive at camp as you dig deeper. They hint at what's in the next layer and lead to the big goal: an ancient civilization deep in the ice. Section 6.14.

| File | Job |
|---|---|
| `rumor_letter.gd` (+ `data/rumors/*.tres`) | One letter: sender, title, text, and when it arrives (pit started, layer reached, all finds freed) |
| `rumor_service.gd` | Host watches carves for the deepest layer reached and delivers letters to everyone; saved as the delivered ids |
| `snowbird.gd` | Cosmetic: the snowbird that flies in with each letter and lands by the sell crate |
| `rumor_cheats.gd` | `letter <id>`: deliver a letter now |

Add a letter by dropping a new `.tres` in `data/rumors/`; no code change needed.
**Debug:** F3 "Rumors" panel (deepest layer, delivered letters).
