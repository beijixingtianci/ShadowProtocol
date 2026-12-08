extends SceneTree

## 레벨 JSON 전부 × 난이도 4 → 클리어 가능성 · 난이도 불변 조건 · 경비 상한
##   godot --headless --path . -s tests/test_levels.gd -- <레벨 JSON 폴더>
## 폴더를 안 주면 res://levels/level_data.json 하나만 검사한다.
## 결과 표는 user://_tests/levels_result.json

var passed := 0
var failed := 0
var rows: Array = []


func _initialize() -> void:
	call_deferred("_run")


func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL ", msg)


func _run() -> void:
	var files: Array = []
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		var d := DirAccess.open(args[0])
		if d != null:
			for f in d.get_files():
				if f.ends_with(".json"):
					files.append(args[0].path_join(f))
	files.sort()
	files.append(ProjectSettings.globalize_path("res://levels/level_data.json"))
	var holder := Node2D.new()
	root.add_child(holder)
	var LL = load("res://scripts/LevelLoader.gd")
	for path in files:
		for diff in range(4):
			var loader := Node2D.new()
			loader.set_script(LL)
			loader.add_to_group("level_loader")
			holder.add_child(loader)
			var t0 := Time.get_ticks_usec()
			var ok_file: bool = loader.build(path, 0, diff)
			var build_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			await frames(2)
			var tag: String = "%s d%d" % [path.get_file(), diff]
			var v: Dictionary = loader.verify_solvable(loader.door_plans())
			check(ok_file, tag + " JSON 읽기")
			check(bool(v.get("ok", false)), tag + " 클리어 가능 " + str(v.get("problems", [])))

			var enemies: Array = get_nodes_in_group("enemies")
			var per_room: Dictionary = {}
			var in_corridor := 0
			for e in enemies:
				var r: Dictionary = loader.room_at(e.global_position)
				if r.is_empty():
					in_corridor += 1
				else:
					per_room[r["id"]] = per_room.get(r["id"], 0) + 1
			var covers: Dictionary = {}
			for c in get_nodes_in_group("covers"):
				var r2: Dictionary = loader.room_at(c.global_position)
				if not r2.is_empty():
					covers[r2["id"]] = covers.get(r2["id"], 0) + 1
			var max_enemy := 0
			var min_cover := 99
			var safe_violation := 0
			var crossroads := 0
			var want := 0
			for room in loader.rooms:
				var n: int = per_room.get(room["id"], 0)
				max_enemy = maxi(max_enemy, n)
				want += int(room["params"].get("num_patrols", 0))
				# 안전 방 = ENTRY 또는 safe_zone (OBSERVATION 의 안전 여부는 진화가 정하는 safe_zone 을 따른다)
				if (room["type"] == "ENTRY" or bool(room.get("safe_zone", false))) and n > 0:
					safe_violation += 1
				# 복도가 방을 거의 다 덮어 복도 아닌 칸이 1칸 이하인 교차로형 방은 예외
				if loader._safe_spawn_tiles(room, 0).size() < 2:
					crossroads += 1
				else:
					min_cover = mini(min_cover, covers.get(room["id"], 0))
			var budget: int = int(loader.GUARD_BUDGET[diff])
			check(enemies.size() <= budget, tag + " 경비 수 ≤ 상한 (%d / %d)" % [enemies.size(), budget])
			check(max_enemy <= 4, tag + " 방당 적 ≤ 4 (%d)" % max_enemy)
			check(min_cover >= 2, tag + " 방당 엄폐물 ≥ 2 (%d)" % min_cover)
			check(safe_violation == 0, tag + " 안전 방 적 0 (위반 %d)" % safe_violation)
			check(loader.difficulty_hp() >= 1 and loader.difficulty_kills() >= 1, tag + " HP·칼 ≥ 1")
			# 복도 경비의 순찰 경로가 모두 바닥 위이고 안전 방에 들어가지 않는다
			var bad_wp := 0
			for e2 in enemies:
				if not loader.room_at(e2.global_position).is_empty():
					continue
				for wp in e2.waypoints:
					var tt := Vector2i(int(floor(wp.x / 32.0)), int(floor(wp.y / 32.0)))
					var rr: Dictionary = loader.room_at(wp)
					if not loader._floor_tiles.has(tt) or (not rr.is_empty() and loader._no_guard_room(rr)):
						bad_wp += 1
			check(bad_wp == 0, tag + " 복도 순찰 경로 정상 (이상 %d)" % bad_wp)
			# 엄폐물이 통로를 끊지 않는다
			var blocked: Dictionary = {}
			for cv in get_nodes_in_group("covers"):
				blocked[Vector2i(int(floor(cv.global_position.x / 32.0)), int(floor(cv.global_position.y / 32.0)))] = true
			var entry_t := Vector2i(-1, -1)
			for room2 in loader.rooms:
				if room2["type"] == "ENTRY":
					entry_t = Vector2i(room2["ctx"], room2["cty"])
			var reach_c: Dictionary = loader._flood(entry_t, blocked)
			var blocked_floor := 0
			for bt in blocked:
				if loader._floor_tiles.has(bt):
					blocked_floor += 1
			check(reach_c.size() == loader._floor_tiles.size() - blocked_floor, tag + " 엄폐물이 통로를 막지 않음")
			rows.append({"file": path.get_file(), "diff": diff, "ok": bool(v.get("ok", false)), "rooms": loader.rooms.size(),
				"enemies": enemies.size(), "in_corridor": in_corridor, "want": want, "budget": budget,
				"max_enemy": max_enemy, "rooms_guarded": per_room.size(), "min_cover": min_cover, "crossroads": crossroads, "build_ms": snappedf(build_ms, 0.1)})
			loader.queue_free()
			await frames(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://_tests"))
	var f2 := FileAccess.open("user://_tests/levels_result.json", FileAccess.WRITE)
	f2.store_string(JSON.stringify(rows, " "))
	f2.close()
	print("[levels] builds=%d passed=%d failed=%d" % [rows.size(), passed, failed])
	quit(0)
