## SelfReport — 플레이 직후 체감 긴장도 기록 (실험 모드에서만)
##
## 게임이 끝나면 결과 화면보다 먼저 띄운다. 계산된 곡선을 보기 전에 매겨야
## 그 곡선에 끌려가지 않은 "기억 속의 긴장" 이 남기 때문이다.
##
## 지나온 방(visit_log 의 걸음)마다 막대 하나 — 0–10 으로 느낀 긴장을 매긴다.
## 걸음 i 의 값은 구조·실시간 긴장도 trace 의 i 번째 값과 그대로 짝이 된다 (보간 없음).
## 처음엔 모두 비어 있고, 전부 매겨야 완료할 수 있다 (기본값으로 넘기는 것을 막는다).
##
## 완료 → submitted(values 0→1)   건너뛰기 → submitted([])
## class_name 을 쓰지 않는다 — 쓰는 쪽에서 preload 한다.
extends CanvasLayer

const StepRating := preload("res://scripts/StepRating.gd")
const RouteMap := preload("res://scripts/RouteMap.gd")

signal submitted(values: Array)

const PANEL_BG := Color(0.055, 0.065, 0.085, 0.98)
const VIOLET := Color(0.72, 0.55, 0.95)

## 방 타입 → 칸 이름 (약칭 대신 알아보기 쉬운 이름)
const NAME := {
	"ENTRY": "입구", "EXIT": "출구", "OBJECTIVE": "목표", "SIDE_OBJECTIVE": "보조 목표", "TRANSIT": "통로",
	"OBSERVATION": "관측", "HIGH_SECURITY": "고보안", "CHOKE": "병목", "KEY_ROOM": "열쇠 방", "ALT_PATH": "우회로",
}

## 지나온 방 타입 순서 (visit_log 순)
var room_types: Array = []
## 참가자 · 세션 표시
var participant: String = ""
var session: int = 0
## 참고 지도 — LevelLoader.rooms / corridor_records() / 걸음 순서의 방 id
var map_rooms: Array = []
var map_corridors: Array = []
var visit_ids: Array = []

var _rating: Control = null
var _map: Control = null
var _map_caption: Label = null
var _done: Button = null
var _left: Label = null


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()


func _build() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.01, 0.01, 0.03, 0.94)
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1160, 0)
	panel.add_theme_stylebox_override("panel", VisualKit.panel_style(PANEL_BG, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.5), 8))
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var head := HBoxContainer.new()
	root.add_child(head)
	var title := _label("체감 긴장도 기록", 26)
	title.modulate = Color(0.9, 0.92, 0.97)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if participant != "":
		var who := Label.new()
		who.text = Settings.tr_ko("참가자 %s · 세션 %d") % [participant, session]
		who.add_theme_font_size_override("font_size", 13)
		who.modulate = VIOLET
		who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(who)

	var desc := _label("지나온 방마다 그때 느낀 긴장을 0(전혀 없음)~10(매우 긴장)으로 매겨 주세요. 번호는 방에 들어간 순서입니다.", 14)
	desc.modulate = Color(0.72, 0.76, 0.84)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(desc)
	var how := _label("막대를 위아래로 끌기: 값 정하기 · 옆으로 끌기: 이어서 칠하기 · 우클릭: 지우기 · 막대를 가리키면 왼쪽 지도에 그 방이 표시됩니다", 11)
	how.modulate = Color(0.45, 0.50, 0.58)
	root.add_child(how)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# 참고 지도 — 지나온 경로와, 가리킨 막대의 방
	var map_col := VBoxContainer.new()
	map_col.add_theme_constant_override("separation", 4)
	body.add_child(map_col)
	_map = RouteMap.new()
	_map.custom_minimum_size = Vector2(330, 300)
	_map.rooms = map_rooms
	_map.corridors = map_corridors
	_map.visit_ids = visit_ids
	map_col.add_child(_map)
	_map_caption = Label.new()
	_map_caption.add_theme_font_size_override("font_size", 12)
	_map_caption.modulate = Color(1.0, 0.85, 0.4)
	_map_caption.custom_minimum_size = Vector2(330, 0)
	map_col.add_child(_map_caption)
	if map_rooms.is_empty():
		map_col.visible = false

	_rating = StepRating.new()
	_rating.custom_minimum_size = Vector2(0, 320)
	_rating.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var names: Array = []
	for t in room_types:
		names.append(Settings.tr_ko(NAME.get(str(t), str(t))))
	_rating.setup(maxi(room_types.size(), 1), names)
	_rating.changed.connect(_refresh)
	_rating.hovered.connect(_on_bar_hovered)
	body.add_child(_rating)
	_on_bar_hovered(-1)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	_left = Label.new()
	_left.add_theme_font_size_override("font_size", 13)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_left)
	var skip := _button("건너뛰기", false)
	skip.pressed.connect(func(): _submit(false))
	row.add_child(skip)
	_done = _button("완료", true)
	_done.pressed.connect(func(): _submit(true))
	row.add_child(_done)


## 막대에 마우스가 올라가면 지도에 그 방을 강조하고 아래에 이름을 쓴다
func _on_bar_hovered(i: int) -> void:
	if _map != null:
		_map.highlight = i
	if _map_caption == null:
		return
	if i >= 0 and i < room_types.size():
		_map_caption.text = Settings.tr_ko("%d번째 방 · %s") % [i + 1, Settings.tr_ko(NAME.get(str(room_types[i]), str(room_types[i])))]
	else:
		_map_caption.text = Settings.tr_ko("막대를 가리키면 그 방이 노랗게 표시됩니다")


## 남은 칸 수 표시 · 다 채워야 완료 버튼이 켜진다
func _refresh() -> void:
	if _rating == null:
		return
	var left: int = _rating.values.size() - _rating.filled_count()
	_done.disabled = left > 0
	if left > 0:
		_left.text = Settings.tr_ko("남은 방 %d") % left
		_left.modulate = Color(1.0, 0.85, 0.4, 0.85)
	else:
		_left.text = Settings.tr_ko("모두 매겼습니다")
		_left.modulate = Color(0.45, 0.85, 0.6)


func _submit(keep: bool) -> void:
	if keep and _rating.filled_count() < _rating.values.size():
		return
	submitted.emit(_rating.values.duplicate() if keep else [])
	queue_free()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = Settings.tr_ko(text)
	l.add_theme_font_size_override("font_size", size)
	return l


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = Settings.tr_ko(text)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(160 if primary else 120, 40)
	b.add_theme_font_size_override("font_size", 15 if primary else 13)
	var border: Color = VIOLET if primary else Color(1, 1, 1, 0.18)
	var bg: Color = Color(0.12, 0.09, 0.17) if primary else Color(0.07, 0.08, 0.11)
	b.add_theme_stylebox_override("normal", VisualKit.panel_style(bg, border, 6))
	b.add_theme_stylebox_override("hover", VisualKit.panel_style(bg.lightened(0.1), border.lightened(0.2), 6))
	b.add_theme_stylebox_override("pressed", VisualKit.panel_style(bg.darkened(0.2), border, 6))
	b.add_theme_stylebox_override("disabled", VisualKit.panel_style(Color(0.06, 0.06, 0.08), Color(1, 1, 1, 0.08), 6))
	return b
