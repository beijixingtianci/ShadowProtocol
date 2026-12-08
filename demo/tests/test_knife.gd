extends SceneTree

## 투척 칼 시험: 조준 판정 · 소리 없는 처치 · 추격 경비 경직 · 벽 소음 유인 · 사거리 · 칼 없음 · 회수 · 근접 암살의 칼 소모
##   godot --headless --path . -s tests/test_knife.gd
## 헤드리스에서는 마우스가 고정이라, 플레이어가 바라보는 방향(facing)을 읽어 그 방향에 경비를 놓는다.

var passed := 0
var failed := 0
var G: Node
var main: Node
var player: Node2D
var loader: Node
var guards: Array = []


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


func ray(a: Vector2, b: Vector2, mask: int = 1) -> Dictionary:
	return player.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(a, b, mask))


func park(e: Node2D) -> void:
	e.set_physics_process(false)
	e.global_position = Vector2(-90000, -90000 - 100 * guards.find(e))


func knives_on_floor() -> Array:
	var out: Array = []
	for it in get_nodes_in_group("items"):
		if str(it.get("item_kind")) == "knife":
			out.append(it)
	return out


func flying_knives() -> int:
	var n := 0
	for c in main.get_children():
		if c.get_script() == load("res://scripts/Knife.gd"):
			n += 1
	return n


## 플레이어를 pos 에 두고 바라보는 방향을 돌려준다
func place(pos: Vector2) -> Vector2:
	player.global_position = pos
	await frames(3)
	player.get_node("Cam").reset_smoothing()
	await frames(3)
	return Vector2.from_angle(player.facing)


## 카메라가 플레이어를 따라가므로 고정된 마우스 → 바라보는 방향은 어디서나 같다.
## 그 방향으로 need px 이상 막힘이 없는 바닥 칸을 찾아 플레이어를 옮긴다
var facing_dir := Vector2.ZERO


func floor_points() -> Array:
	var out: Array = []
	var i := 0
	for t in loader._floor_tiles.keys():
		i += 1
		if i % 3 == 0:
			out.append(Vector2((t.x + 0.5) * 32.0, (t.y + 0.5) * 32.0))
	return out


func open_spot(need: float) -> Vector2:
	for p in floor_points():
		if not loader.room_at(p).is_empty() and ray(p, p + facing_dir * need).is_empty() 				and ray(p, p - facing_dir * 24.0).is_empty():
			await place(p)
			return Vector2.from_angle(player.facing)
	return Vector2.ZERO


## 바라보는 방향으로 near~far px 사이에 벽이 있는 칸 → 벽 위치
func wall_spot(near: float, far: float) -> Dictionary:
	for p in floor_points():
		if loader.room_at(p).is_empty():
			continue
		var h: Dictionary = ray(p, p + facing_dir * far)
		if not h.is_empty() and p.distance_to(h["position"]) > near and h["collider"].get("wall_type") != null:
			var d: Vector2 = await place(p)
			return {"dir": d, "pos": h["position"]}
	return {}


func _run() -> void:
	G = root.get_node("GameState")
	root.get_node("Settings").experiment_mode = false
	change_scene_to_file("res://scenes/Main.tscn")
	await frames(20)
	main = current_scene
	player = main.get_node("Player")
	loader = main.get_node("Loader")
	G.player_hp = 99
	guards = get_nodes_in_group("enemies")
	for e in guards:
		park(e)
	check(guards.size() >= 3, "경비 %d명" % guards.size())
	check(G.kill_charges == 1, "시작 칼 1자루 (%d)" % G.kill_charges)
	facing_dir = await place(loader.rooms[0]["center"])

	print("[1] 조준 판정 · 소리 없는 처치")
	var d: Vector2 = await open_spot(220.0)
	check(d != Vector2.ZERO, "막힘 없는 방 찾음")
	var target: Node2D = guards[0]
	var listener: Node2D = guards[1]
	target.global_position = player.global_position + d * 160.0
	target.facing = d.angle()
	target.state = 0
	listener.global_position = player.global_position + d * 160.0 + d.orthogonal() * 90.0
	listener.state = 0
	await frames(2)
	Input.action_press("aim")
	await frames(3)
	check(player.is_aiming, "우클릭 → 조준")
	check(player._aim_kind == "enemy", "경비를 겨누면 enemy (%s)" % player._aim_kind)
	Input.action_release("aim")
	await frames(2)
	player._throw_knife()
	check(G.kill_charges == 0 and G.knife_throws == 1, "던지면 칼 0 · 투척 1")
	await frames(20)
	check(not target.alive, "경계 안 한 경비 → 처치")
	check(G.knife_kills == 1, "칼 처치 기록 1")
	check(listener.state == 0, "옆 경비는 소리를 듣지 못함 (state %d)" % listener.state)
	var fl: Array = knives_on_floor()
	check(fl.size() == 1 and fl[0].global_position.distance_to(target.global_position) < 48.0, "칼이 시체 옆에 떨어짐")
	if fl.is_empty():
		print("[test] passed=%d failed=%d" % [passed, failed])
		quit(1)
		return

	print("[2] 칼이 없으면 던질 수 없음 · 회수")
	var before: int = flying_knives()
	player._throw_knife()
	await frames(2)
	check(flying_knives() == before and G.kill_charges == 0, "칼 0 → 투척 안 됨")
	player.global_position = fl[0].global_position + Vector2(10, 0)
	await frames(3)
	player._do_interact()
	await frames(30)
	check(G.kill_charges == 1, "F → 칼 회수 (%d)" % G.kill_charges)
	check(knives_on_floor().is_empty(), "바닥의 칼이 사라짐")
	park(listener)

	print("[3] 추격 중인 경비 → 경직")
	d = await open_spot(220.0)
	var chaser: Node2D = guards[2]
	chaser.global_position = player.global_position + d * 150.0
	chaser._enter_alert()          # 추격 상태로 만들되, 칼이 날아가는 동안 옆으로 비켜나지 않게 이동은 멈춘다
	chaser.set_physics_process(false)
	await frames(1)
	player._throw_knife()
	await frames(12)
	check(chaser.alive, "추격 경비는 죽지 않음")
	check(chaser.state == 3 and absf(chaser._stun - 1.2) < 0.01, "추격 상태에서 경직 %.2f초" % chaser._stun)
	await frames(10)
	for k in knives_on_floor():
		player.global_position = k.global_position
		await frames(2)
		player._do_interact()
	park(chaser)
	G.kill_charges = 1

	print("[4] 사거리 300px")
	d = await open_spot(340.0)
	var start: Vector2 = player.global_position
	player._throw_knife()
	await frames(30)
	var landed: Array = knives_on_floor()
	check(landed.size() == 1, "빗나간 칼이 바닥에 떨어짐")
	if landed.size() == 1:
		var dist: float = start.distance_to(landed[0].global_position)
		check(dist > 260.0 and dist < 330.0, "사거리 %.0fpx" % dist)
		player.global_position = landed[0].global_position
		await frames(2)
		player._do_interact()

	print("[5] 벽 명중 → 소음으로 유인")
	var ws: Dictionary = await wall_spot(120.0, 290.0)
	check(not ws.is_empty(), "앞에 벽이 있는 방 찾음")
	if not ws.is_empty():
		var lure: Node2D = guards[1]
		lure.global_position = ws["pos"] - ws["dir"] * 60.0 + ws["dir"].orthogonal() * 80.0
		lure.state = 0
		Input.action_press("aim")
		await frames(3)
		check(player._aim_kind == "wall", "벽을 겨누면 wall (%s)" % player._aim_kind)
		Input.action_release("aim")
		player._throw_knife()
		await frames(20)
		check(lure.state == 1, "벽 소음 → 경비 조사 (state %d)" % lure.state)
		var kk: Array = knives_on_floor()
		check(kk.size() == 1 and kk[0].global_position.distance_to(ws["pos"]) < 40.0, "칼이 벽 앞에 떨어짐")
		for k2 in kk:
			player.global_position = k2.global_position
			await frames(2)
			player._do_interact()
		park(lure)

	print("[6] 근접 암살도 칼을 쓰고 시체 옆에 떨어뜨림")
	d = await open_spot(120.0)
	var victim: Node2D = guards[guards.size() - 1]
	victim.global_position = player.global_position + d * 36.0
	victim.facing = d.angle()      # 플레이어를 등지고 있다
	victim.state = 0
	await frames(2)
	var kc: int = G.kill_charges
	player._do_assassinate()
	await frames(4)
	check(not victim.alive, "배후 암살 성공")
	check(G.kill_charges == kc - 1, "칼 1 소모 (%d → %d)" % [kc, G.kill_charges])
	var near: bool = false
	for k3 in knives_on_floor():
		if k3.global_position.distance_to(victim.global_position) < 70.0:
			near = true
	check(near, "칼이 시체 옆에 떨어짐")
	player._do_assassinate()
	check(G.kill_charges == 0, "칼 0 → 암살 불가")

	print("[test] passed=%d failed=%d" % [passed, failed])
	quit(0)
