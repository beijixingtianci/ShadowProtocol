extends SceneTree

## 보고서 · 발표용 화면 (user://_tests/shots/)
##   godot --path . -s tests/shots_report.gd
## 체감 기록 화면의 막대 값은 화면 예시용으로 넣은 값이다 (실험 데이터 아님).

var OUT: String = ProjectSettings.globalize_path("user://_tests/shots/")
var G: Node
var S: Node


func _initialize() -> void:
	call_deferred("_run")


func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	G = root.get_node("GameState")
	S = root.get_node("Settings")
	var saved_mode: bool = S.experiment_mode
	var saved_dir: String = S.playtest_dir
	S.experiment_mode = false

	change_scene_to_file("res://scenes/TitleScreen.tscn")
	await frames(60)
	await snap("01_title.png")
	change_scene_to_file("res://scenes/StartScreen.tscn")
	await frames(40)
	await snap("02_start.png")

	# 플레이 화면 — 경비가 여럿 있는 방
	change_scene_to_file("res://scenes/Main.tscn")
	await frames(40)
	var main: Node = current_scene
	var player: Node2D = main.get_node("Player")
	var loader: Node = main.get_node("Loader")
	G.player_hp = 99
	var target: Dictionary = {}
	var best_n := 0
	for r in loader.rooms:
		var n := 0
		for e in get_nodes_in_group("enemies"):
			if loader.room_at(e.global_position).get("id", "") == r["id"]:
				n += 1
		if n > best_n:
			best_n = n
			target = r
	player.global_position = target["center"] + Vector2(-140, 70)
	await frames(10)
	player.get_node("Cam").reset_smoothing()
	await frames(40)
	await snap("03_play.png")
	var ev := InputEventAction.new()
	ev.action = "map_toggle"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(20)
	await snap("04_minimap.png")
	Input.parse_input_event(ev)
	paused = false
	await frames(10)

	# 실험 모드 — AI 경로를 따라 방을 지나간 뒤 체감 기록
	S.experiment_mode = true
	S.playtest_dir = OUT + "pt"
	change_scene_to_file("res://scenes/Main.tscn")
	await frames(30)
	main = current_scene
	player = main.get_node("Player")
	loader = main.get_node("Loader")
	G.player_hp = 99
	for e in get_nodes_in_group("enemies"):
		e.set_physics_process(false)
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_data.json"))
	var path: Array = data["simulation_results"]["shortest_path"]["path"]
	for rid in path:
		player.global_position = loader.room_by_id[rid]["center"]
		await frames(8)
	G.finish(true)
	await frames(6)
	var sr = main._self_report
	var rt: Control = sr._rating
	var demo := [1, 3, 3, 6, 4, 2, 5, 6, 7, 5, 8, 7, 6, 6, 5, 6, 7, 6, 5, 5]
	for i in range(rt.values.size()):
		rt.values[i] = float(demo[i % demo.size()]) / 10.0
	sr._refresh()
	rt._hover = 7
	rt.queue_redraw()
	sr._on_bar_hovered(7)
	await frames(4)
	await snap("05_selfreport.png")
	sr._submit(true)
	await frames(90)
	await snap("06_result.png")
	main._on_norm_toggled()
	await frames(10)
	await snap("07_result_norm.png")

	S.experiment_mode = saved_mode
	S.playtest_dir = saved_dir
	var sp = load("res://scripts/SettingsPanel.gd").new()
	change_scene_to_file("res://scenes/TitleScreen.tscn")
	await frames(10)
	root.add_child(sp)
	await frames(10)
	await snap("08_settings.png")
	print("[shots] done ", OUT)
	quit(0)
