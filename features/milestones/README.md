# Milestones

Pit depth milestones (Avery). Section 6.27.

| File | Job |
|---|---|
| `milestone_service.gd` | Host: the deepest ice any chip or machine cut in this pit; at each milestone depth a message for everyone. Upgrades with `min_depth` (`UpgradeDefinition`) can only be bought once that deep (`UpgradeService.depth_allows`). Save section `milestones`, reset by a new pit |
| `milestone_config.gd` (+ `data/milestones/milestone_config.tres`) | Depths, names, what each unlocks |

Milestones (the pit is 42 m deep): 3 m Firn (a celebration only; bears now need 3 igloos in Bearville), 7 m Glacier Ice (Conveyor Belts + Block Compactor, Belt Splitter, Storage Silo), 12 m Blue Ice (Second Ice Robot, Ice Polisher, Sorter), 18 m Ancient Blue Ice (Grand Opening, Winter Festival, Penguin Tour Guide), 25 m Black Ice (blast charges, later), 33 m Primordial Ice (Bear Artist).

**Debug:** F3 "Milestones"; cheat `depth_reach <m>`.
