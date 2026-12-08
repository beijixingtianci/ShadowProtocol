extends SceneTree

## 시스템 시험: 긴장도 계산 일치 · 이동 속도 · 소리 감쇠 · 경비 강등 체인 · 일시정지 · 번역 누락 · 720p 배치
##   godot --path . -s tests/test_systems.gd        (렌더링 모드)
## 설정 파일의 언어는 시험 뒤 원래대로 저장한다.

var passed := 0
var failed := 0
var G: Node
var S: Node
var main: Node
var player: Node2D
var loader: Node


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS ", msg)
	else:
		failed += 1
		print("  FAIL ", msg)


func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame


func load_main() -> void:
	change_scene_to_file("res://scenes/Main.tscn")
	await frames(20)
	main = current_scene
	player = main.get_node("Player")
	loader = main.get_node("Loader")
	G.player_hp = 99


func park_enemies() -> void:
	for e in get_nodes_in_group("enemies"):
		e.set_physics_process(false)
		e.global_position = Vector2(-90000, -90000)


func hangul(s: String) -> bool:
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 0xAC00 and c <= 0xD7A3:
			return true
	return false


func untranslated(n: Node, out: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if (n is Label or n is Button) and hangul(n.text) and n.text != "한국어":   # 언어 이름은 원어 그대로
		out.append(n.text.substr(0, 40))
	for c in n.get_children():
		untranslated(c, out)


func offscreen(n: Node, out: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is Control and (n is Label or n is Button or n is PanelContainer):
		var r: Rect2 = n.get_global_rect()
		if r.size.x > 0 and not Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0).encloses(r):
			out.append("%s %s" % [n.get_class(), str(r)])
	for c in n.get_children():
		offscreen(c, out)


func _run() -> void:
	G = root.get_node("GameState")
	S = root.get_node("Settings")
	S.experiment_mode = false
	var TT = load("res://scripts/TensionTracker.gd")

	print("[1] 긴장도 계산 일치")
	await load_main()
	park_enemies()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_data.json"))
	for agent in ["shortest_path", "cautious"]:
		var sim: Dictionary = data["simulation_results"][agent]
		G.tension.reset()
		G.visit_log.clear()
		G.keys_held.clear()
		var prev := ""
		var max_err := 0.0
		for i in range(sim["path"].size()):
			var rid: String = sim["path"][i]
			var room: Dictionary = loader.room_by_id[rid]
			var edge: Dictionary = loader.edge_between(prev, rid) if prev != "" else {}
			var t: float = G.record_room_entry(room, edge, loader.out_edges_of(rid), loader.proximity_of(rid))
			var p: String = str(room.get("provides", ""))
			if p != "" and not (p in G.keys_held):
				G.keys_held.append(p)
			max_err = maxf(max_err, absf(t - float(sim["tension_trace"][i])))
			prev = rid
		check(max_err < 0.001, "%s %d걸음 최대 오차 %.6f" % [agent, sim["path"].size(), max_err])
	var gd_fit: float = TT.fitness_vs_target(data["simulation_results"]["shortest_path"]["tension_trace"], G.target_points)
	var py_fit: float = float(data["meta"]["fitness"]["final"])
	check(absf(gd_fit - py_fit) < 0.001, "DTW 적합도 게임 %.6f / Python %.6f" % [gd_fit, py_fit])
	var mm: Array = TT.minmax([0.2, 0.6, 0.4])
	check(is_equal_approx(mm[0], 0.0) and is_equal_approx(mm[1], 1.0) and is_equal_approx(mm[2], 0.5), "최소-최대 정규화 %s" % str(mm))
	check(TT.minmax([0.3, 0.3]) == [0.5, 0.5], "값이 모두 같으면 0.5")

	print("[2] 이동 속도")
	await load_main()
	park_enemies()
	var best: Dictionary = {}
	for r in loader.rooms:
		if best.is_empty() or int(r["w"]) > int(best["w"]):
			best = r
	var speeds: Dictionary = {}
	for mode in ["walk", "sprint", "sneak"]:
		player.global_position = best["center"] - Vector2(float(best["w"]) * 16.0 * 0.6, 0)
		await frames(3)
		if mode == "sprint":
			Input.action_press("sprint")
		if mode == "sneak":
			Input.action_press("hide")
		Input.action_press("move_right")
		await frames(26)
		speeds[mode] = snappedf(player.velocity.length(), 0.1)
		Input.action_release("move_right")
		Input.action_release("sprint")
		Input.action_release("hide")
		await frames(3)
	check(absf(speeds["walk"] - 130.0) < 1.0, "보행 %.1f px/s" % speeds["walk"])
	check(absf(speeds["sprint"] - 235.0) < 1.0, "질주 %.1f px/s" % speeds["sprint"])
	check(absf(speeds["sneak"] - 49.4) < 1.0, "은신 %.1f px/s" % speeds["sneak"])

	print("[3] 소리 · 감쇠")
	var snd: Node = root.get_node("SoundSystem")
	var c: Vector2 = best["center"]
	check(is_equal_approx(snd._attenuate(c, c + Vector2(40, 0), 100.0), 100.0), "막힘 없음 → 감쇠 없음")
	var hit: Dictionary = player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(c, c + Vector2(2000, 0), 1))
	if not hit.is_empty():
		var wr: float = snd._attenuate(hit["position"] - Vector2(30, 0), hit["position"] + Vector2(30, 0), 100.0)
		check(wr > 0.0 and wr < 100.0, "장애물 너머 → 감쇠 (100 → %.1f)" % wr)
	var guard: Node2D = get_nodes_in_group("enemies")[0]
	guard.set_physics_process(true)
	guard.global_position = c + Vector2(60, 0)
	guard.state = 0
	player.global_position = c + Vector2(-400, -400)
	snd.emit_noise(c, 90.0)
	await frames(2)
	check(guard.state == 1, "보행 소음 60px → 조사 (state %d)" % guard.state)
	guard.state = 0
	guard.global_position = c + Vector2(150, 0)
	snd.emit_noise(c, 90.0)
	await frames(2)
	check(guard.state == 0, "150px → 반응 없음 (state %d)" % guard.state)

	print("[4] 경비 강등 체인")
	await load_main()
	var guards: Array = get_nodes_in_group("enemies")
	var gd: Node2D = guards[0]
	for e in guards:
		if e != gd:
			e.set_physics_process(false)
			e.global_position = Vector2(-90000, -90000)
	var far_room: Dictionary = {}
	var far_d := 0.0
	for r in loader.rooms:
		var d: float = r["center"].distance_to(gd.global_position)
		if d > far_d:
			far_d = d
			far_room = r
	player.global_position = far_room["center"]
	await frames(3)
	Engine.time_scale = 4.0
	gd._enter_alert()
	var sim_t := 0.0
	var changes: Array = [[0.0, gd.state]]
	while sim_t < 30.0:
		await physics_frame
		sim_t += Engine.time_scale / float(Engine.physics_ticks_per_second)
		if gd.state != changes[-1][1]:
			changes.append([snappedf(sim_t, 0.01), gd.state])
		if gd.state == 0:
			break
	Engine.time_scale = 1.0
	var seq: Array = []
	for ch in changes:
		seq.append(ch[1])
	check(seq == [3, 2, 1, 0], "상태 순서 %s" % str(seq))
	if changes.size() >= 2:
		check(absf(changes[1][0] - 1.5) < 0.25, "추격 유예 %.2f s" % changes[1][0])

	print("[5] 일시정지")
	await load_main()
	park_enemies()
	main._handle_esc()
	await process_frame
	check(paused, "ESC → 일시정지")
	var ev := InputEventAction.new()
	ev.action = "map_toggle"
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	check(paused, "일시정지 중 지도 열기 → 정지 유지")
	paused = false
	await frames(2)

	print("[6] 중국어 번역 누락 / 화면 밖 컨트롤")
	var lang0: String = S.language
	S.language = "zh"
	S.settings_changed.emit()
	var miss_all: Dictionary = {}
	var off_all: Dictionary = {}
	for name in ["TitleScreen", "StartScreen"]:
		change_scene_to_file("res://scenes/%s.tscn" % name)
		await frames(15)
		var m: Array = []
		untranslated(current_scene, m)
		var o: Array = []
		offscreen(current_scene, o)
		miss_all[name] = m
		off_all[name] = o
	var sp = load("res://scripts/SettingsPanel.gd").new()
	root.add_child(sp)
	await frames(5)
	var m2: Array = []
	untranslated(sp, m2)
	var o2: Array = []
	offscreen(sp, o2)
	miss_all["SettingsPanel"] = m2
	off_all["SettingsPanel"] = o2
	sp.queue_free()
	await load_main()
	park_enemies()
	G.finish(false)
	await frames(5)
	var m4: Array = []
	untranslated(main, m4)
	var o4: Array = []
	offscreen(main, o4)
	miss_all["Result"] = m4
	off_all["Result"] = o4
	main._on_norm_toggled()
	await frames(3)
	var m5: Array = []
	untranslated(main, m5)
	miss_all["Result(정규화)"] = m5
	var sr = load("res://scripts/SelfReport.gd").new()
	sr.room_types = ["ENTRY", "TRANSIT", "OBJECTIVE", "KEY_ROOM", "EXIT"]
	sr.participant = "P01"
	sr.session = 1
	sr.map_rooms = loader.rooms
	sr.map_corridors = loader.corridor_records()
	sr.visit_ids = [loader.rooms[0]["id"], loader.rooms[1]["id"]]
	root.add_child(sr)
	await frames(3)
	var m6: Array = []
	untranslated(sr, m6)
	var o6: Array = []
	offscreen(sr, o6)
	miss_all["SelfReport"] = m6
	off_all["SelfReport"] = o6
	sr.queue_free()
	for k in miss_all:
		check(miss_all[k].is_empty(), "%s 번역 누락 %s" % [k, str(miss_all[k])])
	for k2 in off_all:
		check(off_all[k2].is_empty(), "%s 화면 밖 %s" % [k2, str(off_all[k2])])
	S.language = lang0
	S.save_settings()   # 도중에 저장된 zh 를 원래 값으로
	S.settings_changed.emit()

	print("[test] passed=%d failed=%d" % [passed, failed])
	quit(0)
