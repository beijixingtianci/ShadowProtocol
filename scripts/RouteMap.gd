## RouteMap — 체감 기록 창의 참고 지도
##
## 레벨 전체(방 · 복도)를 작게 그리고, 지나온 순서대로 경로를 잇는다.
## highlight 에 걸음 번호를 넣으면 그 걸음의 방을 노랗게 강조한다 (막대에 마우스를 올렸을 때).
##   rooms      LevelLoader.rooms  [{id, type, tx, ty, w, h, ...}]
##   corridors  LevelLoader.corridor_records()  [{segs: [{x, y, w, h}], ...}]
##   visit_ids  걸음 순서의 방 id  (visit_log 순)
## class_name 을 쓰지 않는다 — 쓰는 쪽에서 preload 한다.
extends Control

const ROUTE := Color(0.72, 0.55, 0.95)
const ACTIVE := Color(1.0, 0.85, 0.4)

var rooms: Array = []
var corridors: Array = []
var visit_ids: Array = []
var highlight: int = -1:
	set(v):
		if v != highlight:
			highlight = v
			queue_redraw()

var _origin := Vector2.ZERO   ## 타일 좌표 원점
var _scale: float = 1.0       ## 타일 → 픽셀
var _offset := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _fit() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for r in rooms:
		lo = lo.min(Vector2(r["tx"], r["ty"]))
		hi = hi.max(Vector2(float(r["tx"]) + float(r["w"]), float(r["ty"]) + float(r["h"])))
	for c in corridors:
		for s in c.get("segs", []):
			lo = lo.min(Vector2(s["x"], s["y"]))
			hi = hi.max(Vector2(float(s["x"]) + float(s["w"]), float(s["y"]) + float(s["h"])))
	if lo.x == INF:
		return
	var span: Vector2 = (hi - lo).max(Vector2.ONE)
	var area: Vector2 = size - Vector2(16, 16)
	_scale = minf(area.x / span.x, area.y / span.y)
	_origin = lo
	_offset = Vector2(8, 8) + (area - span * _scale) * 0.5


func _px(tile: Vector2) -> Vector2:
	return _offset + (tile - _origin) * _scale


func _room_rect(r: Dictionary) -> Rect2:
	return Rect2(_px(Vector2(r["tx"], r["ty"])), Vector2(r["w"], r["h"]) * _scale)


func _room_center(r: Dictionary) -> Vector2:
	return _room_rect(r).get_center()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.12), true)
	if rooms.is_empty():
		return
	_fit()
	var font := ThemeDB.fallback_font
	var by_id: Dictionary = {}
	for r in rooms:
		by_id[str(r["id"])] = r

	# 복도
	for c in corridors:
		for s in c.get("segs", []):
			draw_rect(Rect2(_px(Vector2(s["x"], s["y"])), Vector2(s["w"], s["h"]) * _scale), Color(1, 1, 1, 0.10), true)

	# 방 — 지나간 방은 밝게
	var visited: Dictionary = {}
	for vid in visit_ids:
		visited[str(vid)] = true
	for r in rooms:
		var rr: Rect2 = _room_rect(r)
		var seen: bool = visited.has(str(r["id"]))
		draw_rect(rr, Color(0.30, 0.34, 0.42) if seen else Color(0.16, 0.18, 0.22), true)
		draw_rect(rr, Color(1, 1, 1, 0.18), false, 1.0)

	# 지나온 경로
	var pts := PackedVector2Array()
	for vid in visit_ids:
		if by_id.has(str(vid)):
			pts.append(_room_center(by_id[str(vid)]))
	if pts.size() >= 2:
		draw_polyline(pts, Color(ROUTE.r, ROUTE.g, ROUTE.b, 0.75), 2.0, true)

	# 방마다 들른 걸음 번호 (여러 번 들르면 "2·6")
	if font != null:
		var nums: Dictionary = {}
		for i in range(visit_ids.size()):
			var k: String = str(visit_ids[i])
			if not nums.has(k):
				nums[k] = []
			nums[k].append(str(i + 1))
		for k in nums.keys():
			if not by_id.has(k):
				continue
			var txt: String = "·".join(nums[k])
			var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var cpos: Vector2 = _room_center(by_id[k])
			draw_string(font, cpos + Vector2(-tw * 0.5, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.8))

	# 강조 — 마우스가 올라간 막대의 방
	if highlight >= 0 and highlight < visit_ids.size() and by_id.has(str(visit_ids[highlight])):
		var hr: Rect2 = _room_rect(by_id[str(visit_ids[highlight])])
		draw_rect(hr.grow(2.0), Color(ACTIVE.r, ACTIVE.g, ACTIVE.b, 0.30), true)
		draw_rect(hr.grow(2.0), ACTIVE, false, 2.5)
		if font != null:
			var label: String = str(highlight + 1)
			var lw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, hr.get_center() + Vector2(-lw * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.08, 0.02))
