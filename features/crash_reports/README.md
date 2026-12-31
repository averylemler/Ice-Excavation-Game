# Crash reports

Notices at the start that the last session crashed and writes a report the player can share. Section 6.37. Autoload `CrashReports`.

| File | Job |
|---|---|
| `crash_reports.gd` | The marker file, the report, opening the folder |
| `crash_config.gd` (+ `data/crash_reports/crash_config.tres`) | Reports kept, how much of the log goes in |
| `crash_cheats.gd` | F3 "Crash logs" panel; `crash_report`, `crash_folder` |

The card on the title screen is `features/ui/title/crash_notice.gd`. Only exported games watch for crashes (the editor's Stop button looks like one).
