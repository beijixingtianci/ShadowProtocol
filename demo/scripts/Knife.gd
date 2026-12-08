## Knife — 던진 칼 (투사체)
##
## 매 물리 프레임 이동 구간을 레이캐스트로 검사한다 (벽·엄폐물·문 = 레이어 1, 경비 = 레이어 4).
##   경비에 맞음 — 소리 없음. 추격 중이 아니면 즉사, 추격 중이면 잠깐 경직만.
##                 칼은 그 자리(쓰러진 경비 옆)에 떨어진다.
##   벽에 맞음   — 맞은 지점에서 소리(NOISE_WALL) → 듣는 경비가 조사하러 온다.
##                 칼은 벽 앞에 떨어진다.
##   사거리 끝   — 소리 없이 바닥에 떨어진다.
## 떨어진 칼은 Item("knife") 이 되어 F 로 회수한다 (칼 수 = 암살 횟수).
extends Node2D

const SPEED: float = 900.0
const MAX_RANGE: float = 300.0
const NOISE_WALL: float = 220.0
const STAGGER_SEC: float = 1.2

var direction: Vector2 = Vector2.RIGHT
var travelled: float = 0.0
## 던진 사람 (레이캐스트에서 제외)
var thrower_rid: RID

var _done: bool = false


func _ready() -> void:
	z_index = 11
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if _done:
		return
	var step: float = minf(SPEED * delta, MAX_RANGE - travelled)
	var from: Vector2 = global_position
	var to: Vector2 = from + direction * step

	var q := PhysicsRayQueryParameters2D.create(from, to, 1 | 4)
	if thrower_rid.is_valid():
		q.exclude = [thrower_rid]
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_on_hit(hit)
		return

	global_position = to
	travelled += step
	if travelled >= MAX_RANGE - 0.01:
		# 사거리 끝 — 조용히 떨어진다
		_land(global_position)


func _on_hit(hit: Dictionary) -> void:
	var pos: Vector2 = hit["position"]
	var col = hit.get("collider")
	if col != null and col.is_in_group("enemies") and col.get("alive") == true:
		# 경비 — 소리 없이
		if col.call("is_alerted") == true:
			col.call("stagger", STAGGER_SEC)
			GameState.post_message("칼이 빗나갔다 — 경비가 잠시 멈칫한다", Color(1.0, 0.7, 0.4))
		else:
			col.call("die")
			GameState.register_knife_kill()
		_land(col.global_position - direction * 14.0)
		return
	# 벽·엄폐물·문 — 소리가 나서 경비를 끌어들인다.
	# 발생 지점을 벽 앞으로 조금 당긴다 (벽면 위에서 내면 그 벽 자체가 소리를 막는 것으로 계산된다)
	SoundSystem.emit_noise(pos - direction * 6.0, NOISE_WALL)
	var parent := get_parent()
	if parent != null:
		parent.add_child(VisualKit.burst(pos, Color(0.85, 0.85, 0.9), 8, 90.0))
	_land(pos - direction * 12.0)


## 칼을 바닥에 내려놓고 투사체는 사라진다
func _land(pos: Vector2) -> void:
	_done = true
	var parent := get_parent()
	if parent != null:
		var item := Entities.make_item("knife", "")
		item.position = pos
		parent.add_child(item)
	queue_free()


func _draw() -> void:
	# 날 (오른쪽 = 진행 방향)
	draw_colored_polygon(PackedVector2Array([Vector2(9, 0), Vector2(0, -2.4), Vector2(-3, 0), Vector2(0, 2.4)]),
		Color(0.85, 0.88, 0.92))
	draw_line(Vector2(-3, 0), Vector2(-8, 0), Color(0.35, 0.25, 0.18), 2.6)
	# 잔상
	draw_line(Vector2(-10, 0), Vector2(-26, 0), Color(1, 1, 1, 0.18), 1.4)
