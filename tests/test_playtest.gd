extends SceneTree

## 실험 모드 시험: 일반 모드 → 결과 바로 / 실험 모드 → 체감 기록(참고 지도 강조) → 기록 / 건너뛰기
##                 결과 화면 정규화 보기 / 생성 화면 곡선 편집기
##   godot --path . -s tests/test_playtest.gd        (렌더링 모드 — 스크린샷을 user://_tests 에 남긴다)

var OUT: String = ProjectSettings.globalize_path("user://_tests/")
var PT_DIR: String = OUT + "pt_test"
var passed := 0
var failed := 0
var S: Node
var G: Node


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


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name)


func clean_dir() -> void:
	DirAccess.make_dir_recursive_absolute(PT_DIR)
	var d := DirAccess.open(PT_DIR)
	for f in d.get_files():
		d.remove(f)


func pt_files() -> Array:
	var out: Array = []
	for f in DirAccess.open(PT_DIR).get_files():
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


func csv_lines() -> PackedStringArray:
	var p := PT_DIR + "/summary.csv"
	if not FileAccess.file_exists(p):
		return PackedStringArray()
	return FileAccess.get_file_as_string(p).strip_edges().split("\n")


## Main 을 띄우고 방 몇 개를 지나간다 (경비는 치운다)
func play(rooms_to_visit: int) -> Node:
	change_scene_to_file("res://scenes/Main.tscn")
	await frames(20)
	var main: Node = current_scene
	G.player_hp = 99
	for e in get_nodes_in_group("enemies"):
		e.set_physics_process(false)
		e.global_position = Vector2(-90000, -90000)
	var player: Node2D = main.get_node("Player")
	var loader: Node = main.get_node("Loader")
	var k := 0
	for r in loader.rooms:
		if k >= rooms_to_visit:
			break
		player.global_position = r["center"]
		await frames(6)
		k += 1
	return main


func click(ed: Control, pos: Vector2, button := MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ed._gui_input(ev)


func move(ed: Control, pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ed._gui_input(ev)


func _run() -> void:
	S = root.get_node("Settings")
	G = root.get_node("GameState")
	var saved_mode: bool = S.experiment_mode
	var saved_pid: String = S.participant_id
	S.playtest_dir = PT_DIR
	clean_dir()

	print("[1] 일반 모드 — 결과 화면 바로")
	S.experiment_mode = false
	var main: Node = await play(4)
	G.finish(true)
	await frames(4)
	check(main._self_report == null, "체감 기록 창 없음")
	check(main._overlay.visible, "결과 화면 표시")
	check(pt_files().is_empty(), "참가자 기록 없음")

	print("[2] 실험 모드 — 도중 사망 → 체감 기록")
	S.experiment_mode = true
	S.participant_id = "T01"
	main = await play(5)
	var n_steps: int = G.tension.tension_trace.size()
	G.finish(false)
	await frames(4)
	var sr = main._self_report
	check(sr != null, "체감 기록 창 열림")
	check(not main._overlay.visible, "결과 화면은 아직 숨김")
	check(G.session_number == 1, "세션 1 (%d)" % G.session_number)
	main._handle_esc()
	await frames(3)
	check(current_scene == main and main._self_report != null, "ESC 무시")

	# 참고 지도
	var mp: Control = sr._map
	check(mp != null and mp.visible and mp.rooms.size() == main.get_node("Loader").rooms.size(), "참고 지도: 방 %d개" % (mp.rooms.size() if mp else -1))
	check(mp.visit_ids.size() == n_steps, "참고 지도: 경로 %d걸음" % mp.visit_ids.size())
	var rt: Control = sr._rating
	await frames(2)
	check(rt.labels.size() > 0 and str(rt.labels[0]) == "입구", "막대 이름 한국어 (%s)" % str(rt.labels[0]))
	var pr: Rect2 = rt.plot_rect()
	var sw: float = pr.size.x / float(rt.values.size())
	move(rt, Vector2(pr.position.x + sw * 2.5, pr.position.y + 20))
	check(mp.highlight == 2, "막대 3 가리킴 → 지도 강조 %d" % mp.highlight)
	check(sr._map_caption.text.begins_with("3"), "지도 설명: " + sr._map_caption.text)

	# 막대 매기기
	check(sr._done.disabled, "빈 칸이 있으면 완료 꺼짐")
	var y3: float = pr.end.y - 0.3 * pr.size.y
	click(rt, Vector2(pr.position.x + sw * 0.5, y3))
	for i in range(1, rt.values.size()):
		move(rt, Vector2(pr.position.x + sw * (i + 0.5), y3))
	click(rt, Vector2(pr.end.x - 2, y3), MOUSE_BUTTON_LEFT, false)
	click(rt, Vector2(pr.position.x + sw * 1.5, pr.end.y - 0.8 * pr.size.y))
	click(rt, Vector2(pr.position.x + sw * 1.5, 0), MOUSE_BUTTON_LEFT, false)
	move(rt, Vector2(pr.position.x + sw * 1.5, pr.position.y + 20))
	check(not sr._done.disabled, "다 채우면 완료 켜짐")
	await frames(2)
	await snap("shot_selfreport_map.png")
	var expect: Array = rt.values.duplicate()
	sr._submit(true)
	await frames(4)
	var r: Dictionary = G.result
	check(main._self_report == null and main._overlay.visible, "완료 → 결과 화면")
	check(r.get("self_report") != null and r["self_report"]["trace"] == expect, "trace = 매긴 값")
	for k in ["dtw_self_vs_target", "dtw_self_vs_live", "dtw_self_vs_structural",
			"dtw_self_vs_target_norm", "dtw_self_vs_live_norm", "dtw_self_vs_structural_norm",
			"dtw_player_vs_target_norm", "dtw_live_vs_target_norm", "dtw_ai_vs_target_norm"]:
		check(r.has(k) and float(r[k]) >= 0.0, k + " = " + str(r.get(k)))
	var files := pt_files()
	check(files.size() == 1 and str(files[0]).begins_with("T01_s01_"), "기록 파일 " + str(files))
	var lines := csv_lines()
	check(lines.size() == 2 and lines[0].contains("dtw_self_target_norm"), "summary.csv 헤더 + 1줄, 정규화 열 포함")

	# 정규화 보기
	main._on_norm_toggled()
	await frames(2)
	check(main._chart_norm, "정규화 보기 켜짐")
	var shown: Array = []
	for c in main._stats_grid.get_children():
		if c is Label:
			shown.append(c.text)
	check(shown.has("%.4f" % float(r["dtw_self_vs_target_norm"])), "통계에 정규화 DTW 표시")
	await frames(60)
	await snap("shot_result_norm.png")
	main._on_norm_toggled()
	await frames(2)
	check(not main._chart_norm, "다시 원래 보기")

	print("[3] 실험 모드 — 두 번째 세션, 건너뛰기")
	main = await play(3)
	G.finish(true)
	await frames(4)
	check(G.session_number == 2, "세션 2 (%d)" % G.session_number)
	main._self_report._submit(false)
	await frames(4)
	check(G.result.get("self_report", 0) == null, "건너뛰기 → null")
	check(pt_files().size() == 2 and csv_lines().size() == 3, "두 번째 기록")

	print("[4] 생성 화면 곡선 편집기 회귀")
	S.experiment_mode = false
	change_scene_to_file("res://scenes/StartScreen.tscn")
	await frames(20)
	var ss: Node = current_scene
	var pv: Control = ss._preview
	var npts: int = pv.points.size()
	var rect: Rect2 = pv.editor_rect()
	var xa: float = float(pv.points[0][0])
	var xb: float = float(pv.points[1][0])
	var empty := Vector2(rect.position.x + (xa + xb) * 0.5 * rect.size.x, rect.end.y - 0.02 * rect.size.y)
	click(pv, empty)
	click(pv, empty, MOUSE_BUTTON_LEFT, false)
	check(pv.points.size() == npts + 1 and str(ss.params["curve"]) == "custom", "점 추가 → custom")

	S.experiment_mode = saved_mode
	S.participant_id = saved_pid
	print("[test] passed=%d failed=%d" % [passed, failed])
	quit(0)
