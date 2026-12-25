# CLAUDE.md

Godot 4.7.2 game, GDScript only. Before writing code, read `docs/ARCHITECTURE.md`. Non-negotiable rules:

1. Code lives in `res://features/<system>/`. Don't reach into another system's private files.
2. Game state changes ONLY in host-side `_apply_*` methods. Callers use `request_*`. Clients update in `_on_*_applied`.
3. Call down, signal up. No `get_node("../..")`. No new autoloads without updating ARCHITECTURE.md 4.1.
4. Tunable numbers go in `res://data/*.tres`, never hard-coded.
5. UI is read-only: listen to signals, call `request_*`.
6. Static typing on everything. `##` doc comment at the top of every script and on every public method.
7. Scripts under ~300 lines.
8. Every change that adds, moves or renames a feature updates the "Where is X coded" map (ARCHITECTURE.md section 5) in the same commit.
9. New systems add a debug overlay panel and the cheats needed to reproduce bugs.
10. Bug fixes get an entry in `docs/BUGS.md`; technical decisions get an entry in `docs/DECISIONS.md`.
11. Commit messages: `[system] what changed`.
12. A change to how a model or animation looks comes with proof: before and after pictures (`tools/model_lab/before_after.sh`), and for walking bears the paw-step chart (`tools/model_lab/README.md`).
