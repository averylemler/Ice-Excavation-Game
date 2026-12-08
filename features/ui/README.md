# UI

Read-only screens. They listen to service signals and call `request_*`. Section 6.9.

| File | Job |
|---|---|
| `hud/hud.gd` | Money, pack meter, uncovered %, condition (red when low), prompt, messages, Freed! banner |
| `hud/tool_bar.gd` | Bottom row of owned tools, held one highlighted |
| `shop/shop_panel.gd` | Upgrade shop (shop table). "Shop" tab: the next step of each upgrade line, plus what you own |
| `shop/tech_tree_view.gd` | Shop "Tech tree" tab: every line, owned / next (Buy) / locked / coming later |
| `loading/loading_screen.gd` | Loading screen while a pit is built or loaded (begin, step, finish_after_meshing) |
| `loading/melting_block.gd` | The loading screen's melting ice block, drawn with shapes |
| `title/title_screen.gd` (scene `levels/title_screen.tscn`) | Where the game starts: Continue / Play or New pit (pick Small, Standard or Large), Settings, Exit |
| `menus/pit_menu.gd` | The Tab menu in the pit, with Pit, Letters, Cases, Co-op and Settings tabs; new pit with a size; save and quit to the title screen |

Money text formatting: `core/format.gd`.

**Wrong number on screen?** Compare with F3. If F3 is right, the bug is here; if F3 is wrong too, it's in the service.
