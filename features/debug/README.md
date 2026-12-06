# Debug tools

Stripped from release builds. Section 6.11.

| File | Job |
|---|---|
| `debug_overlay.gd` | F3 panels. Each system supplies its own `debug_lines()` |
| `cheat_console.gd` | `~` console. Each feature registers its own cheats in `*_cheats.gd`. Type `help` |

Logging (`autoload/log.gd`): `log <category> off` silences a category.
