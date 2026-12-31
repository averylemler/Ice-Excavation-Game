# UI

Read-only screens. They listen to service signals and call `request_*`. Section 6.9.

| File | Job |
|---|---|
| `hud/hud.gd` | Lays out the HUD: stats card, crosshair, prompt, messages, Freed! banner, hotbar, hints, F1 controls card |
| `hud/stats_card.gd` | Top-right card: money (coin icon), pack (backpack icon, bar), the find you are uncovering (only while there is one) |
| `hud/pit_hud.gd` | Top-left card: depth and layer, the tool it needs, finds and letters |
| `hud/prompt_view.gd`, `hud/prompt_parser.gd` | The prompt under the crosshair with keycap badges ("Press E to sell" -> [E] Sell) |
| `hud/context_hints.gd` | Bottom-left hints that change with what you are doing (source set by `levels/pit_site_ui.gd`) |
| `hud/goal_card.gd` | Top left, under the pit card: the next goal, its key, progress, an arrow and the distance (features/guide) |
| `hud/hint_card.gd` | Top right, under the stats card: a hint the first time something is new (features/guide) |
| `hud/tool_bar.gd` | Bottom hotbar: one icon slot per owned tool, number keys, held one raised with its name |
| `menus/build_menu.gd` | B build menu: a card per buildable thing (icon, what it does, quick key), greyed until bought; picking presses that thing's own key action |
| `menus/bear_roster.gd` | The bear list (job board E, or right-click a bear): every bear, a job icon button per job, Send home, Hire |
| `menus/controls_list.gd` | Every control with its key, read from the Input Map (Settings > Show all controls, F1) |
| `shop/shop_panel.gd` | Upgrade shop (shop table) as a tech tree: categories on the left, the tree in the middle, the picked upgrade on the right |
| `shop/tech_tree_view.gd` | One category's tree: a card per upgrade and lines to what it unlocks; paths (Bears / Robots) under headers |
| `shop/tech_node_card.gd` | One card: name, price or what it waits for, coloured owned / can buy / short of money / locked |
| `shop/tech_detail_panel.gd` | The picked upgrade: what it does, what it needs (also from other categories), Buy |
| `loading/loading_screen.gd` | Loading screen while a pit is built or loaded (begin, step, finish_after_meshing) |
| `loading/melting_block.gd` | The loading screen's melting ice block, drawn with shapes |
| `title/title_screen.gd` (scene `levels/title_screen.tscn`) | Where the game starts: Continue / Play or New pit (pick Small, Standard or Large), Settings, Exit |
| `title/backup_list.gd` | Title screen > Go back to an older save |
| `title/crash_notice.gd` | Title screen card after a crash |
| `menus/pit_menu.gd` | The Tab menu in the pit, with Pit, Letters, Cases, Co-op and Settings tabs; new pit with a size; save and quit to the title screen |

Money text formatting: `core/format.gd`. Look (fonts, colours, panels, keycaps, sign text): `core/ui_style.gd` with `data/ui/ui_style.tres`; the menu theme `data/ui/ui_theme.tres` is built from it by `tools/make_ui_theme.gd`. Floating world signs: `core/sign_tag.gd`. Icons: `assets/ui/icons/`, rendered by `tools/make_icons.gd`.

**Debug:** F3 "UI" panel (hints shown, build menu entries); cheats `ui_build`, `ui_controls`, `ui_hints`. Screenshots of every screen: `tools/ui_shots.gd`.

**Wrong number on screen?** Compare with F3. If F3 is right, the bug is here; if F3 is wrong too, it's in the service.
