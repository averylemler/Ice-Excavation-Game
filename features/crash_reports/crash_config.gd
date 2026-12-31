class_name CrashConfig
extends Resource
## Numbers for crash reports. Edit data/crash_reports/crash_config.tres.

## Reports kept on this PC; older ones are deleted.
@export var reports_kept: int = 10
## Lines from the end of the game's log copied into a report.
@export var log_lines: int = 300
## Error lines listed at the top of a report.
@export var error_lines: int = 20
