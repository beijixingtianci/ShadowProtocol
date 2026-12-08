## CurveEditor — 제어점을 끌어 긴장도 곡선을 그리는 컨트롤
##
## 생성 화면에서 목표 곡선을 그릴 때 쓴다.
##   points  [[x, y], ...]  x: 진행도 0→1, y: 긴장도 0→1. 외부 배열을 그대로 참조해 고친다.
##   점 드래그: 이동 (양 끝점은 x 고정, 가운데 점은 이웃을 넘지 못함)
##   빈 곳 클릭: 점 추가 · 우클릭: 점 삭제 (양 끝점 제외)
##   ticks   [{x, label}]  x 축 아래 눈금 (선택)
## 곡선 모양은 TensionTracker.curve_evaluate — Python TensionCurve 와 같은 코사인 보간.
##
## class_name 을 쓰지 않는다 — 쓰는 쪽에서 preload 한다.
extends Control

const TensionTracker := preload("res://scripts/TensionTracker.gd")

## 점을 고치거나 더하거나 지울 때마다
signal edited

const POINT_PICK: float = 10.0   ## 점을 잡는 반경(px)
const MIN_GAP: float = 0.02      ## 이웃 점과의 최소 x 간격
const TEAL := Color(0.35, 0.85, 0.80)
const ACTIVE := Color(1.0, 0.85, 0.4)

var points: Array = []
var ticks: Array = []
## 오른쪽 위에 보일 표시 (예: "사용자 정의 곡선"). 비우면 없음
var tag_text: String = ""
var line_color: Color = TEAL

var _drag_idx: int = -1
var _hover_idx: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		_hover_idx = -1
		queue_redraw())


## 다른 곡선으로 바꿀 때만 잡고 있던 점을 놓는다 (같은 배열이면 드래그 중이므로 유지)
func set_points(p: Array) -> void:
	if not is_same(p, points):
		_drag_idx = -1
		_hover_idx = -1
	points = p
	queue_redraw()


## 편집 영역 — 눈금이 있으면 아래에 이름 쓸 자리를 남긴다
func editor_rect() -> Rect2:
	var bottom: float = 34.0 if not ticks.is_empty() else 12.0
	return Rect2(Vector2(12, 12), size - Vector2(24, 12 + bottom))


func pt_to_px(p: Array) -> Vector2:
	var r: Rect2 = editor_rect()
	return Vector2(r.position.x + float(p[0]) * r.size.x, r.end.y - float(p[1]) * r.size.y)


func px_to_pt(pos: Vector2) -> Vector2:
	var r: Rect2 = editor_rect()
	return Vector2(clampf((pos.x - r.position.x) / r.size.x, 0.0, 1.0),
		clampf((r.end.y - pos.y) / r.size.y, 0.0, 1.0))


## pos 근처(POINT_PICK px 이내)의 제어점 번호, 없으면 -1
func _pick_point(pos: Vector2) -> int:
	var best: int = -1
	var best_d: float = POINT_PICK
	for i in range(points.size()):
		var d: float = pos.distance_to(pt_to_px(points[i]))
		if d <= best_d:
			best_d = d
			best = i
	return best


func _gui_input(event: InputEvent) -> void:
	if points.size() < 2:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var idx: int = _pick_point(event.position)
			if idx < 0:
				idx = _insert_point(px_to_pt(event.position))
			_drag_idx = idx
			if idx >= 0:
				_move_point(idx, px_to_pt(event.position))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var ridx: int = _pick_point(event.position)
			# 양 끝점은 지울 수 없다 (곡선은 x=0 에서 시작해 x=1 에서 끝나야 한다)
			if ridx > 0 and ridx < points.size() - 1:
				points.remove_at(ridx)
				_hover_idx = -1
				edited.emit()
				queue_redraw()
			accept_event()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_drag_idx = -1
		queue_redraw()
	elif event is InputEventMouseMotion:
		if _drag_idx >= 0:
			_move_point(_drag_idx, px_to_pt(event.position))
		else:
			var h: int = _pick_point(event.position)
			if h != _hover_idx:
				_hover_idx = h
				queue_redraw()


## 빈 곳에 점을 끼워 넣고 그 번호를 돌려준다 (이웃과 너무 가까우면 그 이웃을 잡는다)
func _insert_point(p: Vector2) -> int:
	var at: int = points.size() - 1
	for i in range(1, points.size()):
		if p.x < float(points[i][0]):
			at = i
			break
	if p.x - float(points[at - 1][0]) < MIN_GAP:
		return at - 1
	if float(points[at][0]) - p.x < MIN_GAP:
		return at
	points.insert(at, [snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
	edited.emit()
	return at


## 점 이동 — 끝점은 x 고정, 가운데 점은 이웃을 넘지 못한다
func _move_point(idx: int, p: Vector2) -> void:
	var x: float = p.x
	if idx == 0:
		x = 0.0
	elif idx == points.size() - 1:
		x = 1.0
	else:
		x = clampf(x, float(points[idx - 1][0]) + MIN_GAP, float(points[idx + 1][0]) - MIN_GAP)
	var nx: float = snappedf(x, 0.001)
	var ny: float = snappedf(clampf(p.y, 0.0, 1.0), 0.001)
	if nx == float(points[idx][0]) and ny == float(points[idx][1]):
		return
	points[idx] = [nx, ny]
	edited.emit()
	queue_redraw()


func _draw() -> void:
	if points.size() < 2:
		return
	var inner: Rect2 = editor_rect()
	var font := ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.12), true)
	for g in [0.25, 0.5, 0.75]:
		var gy: float = inner.end.y - g * inner.size.y
		draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), Color(1, 1, 1, 0.08), 1.0)
	draw_rect(inner, Color(1, 1, 1, 0.06), false, 1.0)

	# 아래 눈금 — 이름이 겹치지 않게 간격이 좁으면 몇 개씩 건너뛴다
	if not ticks.is_empty() and font != null:
		var last_end: float = -1e9
		for tk in ticks:
			var tx: float = inner.position.x + float(tk["x"]) * inner.size.x
			draw_line(Vector2(tx, inner.position.y), Vector2(tx, inner.end.y), Color(1, 1, 1, 0.05), 1.0)
			draw_line(Vector2(tx, inner.end.y), Vector2(tx, inner.end.y + 5), Color(1, 1, 1, 0.35), 1.0)
			var lab: String = str(tk.get("label", ""))
			var lw: float = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			if tx - lw * 0.5 > last_end + 4.0:
				draw_string(font, Vector2(tx - lw * 0.5, inner.end.y + 18), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
					Color(1, 1, 1, 0.55))
				last_end = tx + lw * 0.5

	var line := PackedVector2Array()
	var steps: int = 120
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		line.append(pt_to_px([t, TensionTracker.curve_evaluate(points, t)]))
	draw_polyline(line, line_color, 2.5, true)

	# 제어점 — 잡은 점·마우스 아래 점은 크게, 끝점(위아래로만 이동)은 네모
	for i in range(points.size()):
		var c: Vector2 = pt_to_px(points[i])
		var active: bool = i == _drag_idx or i == _hover_idx
		var rad: float = 6.5 if active else 4.5
		var col: Color = ACTIVE if active else Color(0.9, 0.97, 0.95)
		if i == 0 or i == points.size() - 1:
			draw_rect(Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), col, true)
		else:
			draw_circle(c, rad, col)
		if active and font != null:
			draw_string(font, c + Vector2(8, -8), "(%.2f, %.2f)" % [float(points[i][0]), float(points[i][1])],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ACTIVE)

	if font != null:
		draw_string(font, Vector2(inner.position.x + 4, inner.position.y + 12),
			Settings.tr_ko("긴장도"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.35))
		draw_string(font, Vector2(inner.end.x - 44, inner.end.y - 4),
			Settings.tr_ko("진행 →"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.35))
		if tag_text != "":
			var tw: float = font.get_string_size(tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, Vector2(inner.end.x - tw - 4, inner.position.y + 12),
				tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(ACTIVE.r, ACTIVE.g, ACTIVE.b, 0.8))
