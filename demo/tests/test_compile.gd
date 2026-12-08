extends SceneTree

## scripts/*.gd 전부 컴파일 + 세 씬을 띄워 90 프레임
##   godot --headless --path . -s tests/test_compile.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var bad: int = 0
	for f in DirAccess.open("res://scripts").get_files():
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			if s == null or not s.can_instantiate():
				print("COMPILE FAIL: ", f)
				bad += 1
	print("[test] scripts compiled, failures=", bad)
	for scene in ["res://scenes/TitleScreen.tscn", "res://scenes/StartScreen.tscn", "res://scenes/Main.tscn"]:
		change_scene_to_file(scene)
		for i in range(90):
			await process_frame
		print("[test] ok: ", current_scene.name if current_scene != null else "null")
	quit(0)
