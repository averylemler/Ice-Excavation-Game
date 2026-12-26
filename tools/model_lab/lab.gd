extends SceneTree
## Model lab, a dev tool to check models and animations without playing.
##   godot --path . --fixed-fps 60 -s res://tools/model_lab/lab.gd -- <job> <folder> [options]
## Jobs:
##   web      files for the web viewer (models as .glb, pictures, models.json)
##   scan     triangles and a fingerprint of every model (scan.json)
##   shots    pictures in the game's own light (needs scan.json files, see README)
##   compare  before and after pictures side by side, with a report
##   steps    paw-step charts for every bear that walks (steps.json, .png)
## Options: --only=<part of an id>. See README.md for the simple way to run it.
## (The steps live in lab_jobs.gd because autoloads are not visible to the
## script passed with -s.)

var _jobs: RefCounted = null  # kept here so it is not freed before it runs


func _initialize() -> void:
	_jobs = (load("res://tools/model_lab/lab_jobs.gd") as GDScript).new()
	_jobs.call_deferred("run", self, OS.get_cmdline_user_args())
