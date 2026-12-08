extends SceneTree

## 렌더링 모드로 Main 을 10초 돌려 프레임 시간 측정 (경비 전부 활동, 플레이어는 1초마다 다음 방으로)
##   godot --path . --disable-vsync -s tests/test_perf.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.get_node("Settings").experiment_mode = false
	change_scene_to_file("res://scenes/Main.tscn")
	for i in range(30):
		await process_frame
	var main: Node = current_scene
	var player: Node2D = main.get_node("Player")
	var loader: Node = main.get_node("Loader")
	root.get_node("GameState").player_hp = 9999
	var times: Array = []
	var last := Time.get_ticks_usec()
	var k := 0
	var t_end := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < t_end:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		if times.size() % 60 == 0:
			k = (k + 1) % loader.rooms.size()
			player.global_position = loader.rooms[k]["center"]
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var avg: float = sum / times.size()
	print("[perf] frames=%d avg=%.2fms fps=%.1f p95=%.2fms max=%.2fms enemies=%d" % [times.size(), avg, 1000.0 / avg,
		times[int(times.size() * 0.95)], times[-1], get_nodes_in_group("enemies").size()])
	quit(0)
