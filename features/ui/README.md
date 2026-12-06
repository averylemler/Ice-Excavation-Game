# UI

Read-only screens. They listen to service signals and call `request_*`. Section 6.9.

| File | Job |
|---|---|
| `hud/hud.gd` | Money, pack meter, uncovered %, condition (red when low), prompt, messages, Freed! banner |
| `shop/shop_panel.gd` | Upgrade shop (shop table). Shows the next step of each upgrade line, plus what you own |
| `menus/dig_menu.gd` | Tab menu: this dig + Next dig, Levels (replay), Compendium |

Money text formatting: `core/format.gd`.

**Wrong number on screen?** Compare with F3. If F3 is right, the bug is here; if F3 is wrong too, it's in the service.
