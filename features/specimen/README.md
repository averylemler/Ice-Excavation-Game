# Specimen

The frozen creature: how uncovered it is, how damaged it is, and the "Freed!" bonus. Section 6.2 of the architecture doc.

| File | Job |
|---|---|
| `specimen_definition.gd` (+ `data/specimens/*.tres`) | Block size, bonus, damage, freed threshold |
| `specimen_shape.gd` | Turns the placeholder's primitive meshes into a distance function |
| `specimen.gd` | The model node: sample points, exposure check, collision, debug points |
| `specimen_service.gd` | Authority: condition, freed, bonus payout |
| `specimen_cheats.gd` | `specimen_reveal <pct>`, `specimen_points on/off` |
| `placeholder/arctic_fox.tscn` | Fox made of spheres/capsules/cylinders |

**How exposure works:** ~300 points on the fox's surface. A point is "exposed" when there is air 3 cm out from it. Exposure % = exposed / all. Freed at 90 % (data).
**Damage:** only the core of a chip (tool stat `damage_core_ratio`, 30 %) hurts the specimen. Warning to everyone at 10 % condition.
**Debug:** `specimen_points on` draws the points (red buried, green exposed).

**Look:** `look/specimen_surface.gd` gives every placeholder part a bumpy, mottled surface (numbers in `data/specimen_look.tres`). Purely cosmetic. Bought models with their own textures are left alone.
