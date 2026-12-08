## StepRating — 지나온 방마다 막대 하나씩, 느낀 긴장도(0–10)를 끌어서 매기는 컨트롤
##
## 자기 보고(SelfReport) 전용. 막대 i 는 visit_log 의 i 번째 걸음 = 긴장도 trace 의 i 번째 값.
##   values  [float]  0→1, 아직 안 매긴 칸은 -1
##   좌클릭·드래그: 막대 높이 정하기 (옆으로 끌면 지나가는 막대도 같이 칠한다)
##   우클릭: 그 칸 지우기
## class_name 을 쓰지 않는다 — 쓰는 쪽에서 preload 한다.
extends Control

## 칸을 매기거나 지울 때마다
signal changed
## 마우스가 올라간 칸이 바뀔 때 (-1 = 없음) — 참고 지도 강조용
signal hovered(index: int)

const STEPS: float = 10.0          ## 0–10 정수 눈금
const BAR := Color(0.72, 0.55, 0.95)
const ACTIVE := Color(1.0, 0.85, 0.4)
const EMPTY := Color(1, 1, 1, 0.22)

var values: Array = []
## 칸 아래 이름 (예: "TRAN") — values 와 같은 길이
var labels: Array = []

var _dragging: bool = false
var _hover: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		_hover = -1
		hovered.emit(-1)
		queue_redraw())


func setup(count: int, names: Array) -> void:
	values = []
	for i in range(count):
		values.append(-1.0)
	labels = names
	queue_redraw()


func filled_count() -> int:
	var k: int = 0
	for v in values:
		if float(v) >= 0.0:
			k += 1
	return k


## 막대가 서는 영역 — 왼쪽은 0/5/10 눈금, 아래는 칸 이름
func plot_rect() -> Rect2:
	return Rect2(Vector2(34, 14), size - Vector2(34 + 12, 14 + 40))


func slot_at(x: float) -> int:
	var r: Rect2 = plot_rect()
	if values.is_empty() or x < r.position.x or x > r.end.x:
		return -1
	return clampi(int((x - r.position.x) / r.size.x * values.size()), 0, values.size() - 1)


func value_at(y: float) -> float:
	var r: Rect2 = plot_rect()
	var v: float = clampf((r.end.y - y) / r.size.y, 0.0, 1.0)
	return roundf(v * STEPS) / STEPS


func _set_slot(i: int, v: float) -> void:
	if i < 0 or float(values[i]) == v:
		return
	values[i] = v
	changed.emit()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if values.is_empty():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_set_slot(slot_at(event.position.x), value_at(event.position.y))
			queue_redraw()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_set_slot(slot_at(event.position.x), -1.0)
			accept_event()
	elif event is InputEventMouseMotion:
		var s: int = slot_at(event.position.x)
		if _dragging:
			_set_slot(s, value_at(event.position.y))
		if s != _hover:
			_hover = s
			hovered.emit(s)
			queue_redraw()


func _draw() -> void:
	var r: Rect2 = plot_rect()
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.12), true)
	for g in [0.0, 0.5, 1.0]:
		var gy: float = r.end.y - g * r.size.y
		draw_line(Vector2(r.position.x, gy), Vector2(r.end.x, gy), Color(1, 1, 1, 0.10 if g > 0.0 else 0.25), 1.0)
		if font != null:
			draw_string(font, Vector2(6, gy + 4), str(int(g * STEPS)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))
	for g2 in [0.25, 0.75]:
		var gy2: float = r.end.y - g2 * r.size.y
		draw_line(Vector2(r.position.x, gy2), Vector2(r.end.x, gy2), Color(1, 1, 1, 0.04), 1.0)
	var n: int = values.size()
	if n == 0:
		return
	var slot_w: float = r.size.x / float(n)
	var bar_w: float = clampf(slot_w * 0.62, 4.0, 46.0)
	for i in range(n):
		var cx: float = r.position.x + (float(i) + 0.5) * slot_w
		var v: float = float(values[i])
		var hot: bool = i == _hover
		if hot:
			draw_rect(Rect2(r.position.x + i * slot_w, r.position.y, slot_w, r.size.y), Color(1, 1, 1, 0.04), true)
		if v >= 0.0:
			var h: float = maxf(v * r.size.y, 2.0)
			var col: Color = ACTIVE if hot else BAR
			draw_rect(Rect2(cx - bar_w * 0.5, r.end.y - h, bar_w, h), Color(col.r, col.g, col.b, 0.85), true)
			if font != null and slot_w >= 18.0:
				var txt: String = str(int(roundf(v * STEPS)))
				var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_string(font, Vector2(cx - tw * 0.5, r.end.y - h - 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		else:
			# 아직 안 매긴 칸 — 점선 테두리와 ?
			var box := Rect2(cx - bar_w * 0.5, r.end.y - r.size.y * 0.5, bar_w, r.size.y * 0.5)
			for e in [[box.position, Vector2(box.end.x, box.position.y)], [box.position, Vector2(box.position.x, box.end.y)],
					[Vector2(box.end.x, box.position.y), box.end]]:
				draw_dashed_line(e[0], e[1], ACTIVE if hot else EMPTY, 1.0, 4.0)
			if font != null and slot_w >= 14.0:
				draw_string(font, Vector2(cx - 4, box.position.y + box.size.y * 0.5 + 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
					ACTIVE if hot else EMPTY)
		# 칸 이름: 번호 + 방 종류 (좁으면 번호만, 더 좁으면 몇 칸 건너)
		if font != null:
			var num: String = str(i + 1)
			var step_every: int = maxi(1, int(ceil(18.0 / slot_w)))
			if i % step_every == 0 or hot:
				var nw: float = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, Vector2(cx - nw * 0.5, r.end.y + 16), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
					ACTIVE if hot else Color(1, 1, 1, 0.6))
			var lab: String = str(labels[i]) if i < labels.size() else ""
			var lw: float = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			if lab != "" and (lw <= slot_w - 2.0 or hot):
				draw_string(font, Vector2(cx - lw * 0.5, r.end.y + 31), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
					ACTIVE if hot else Color(1, 1, 1, 0.42))
