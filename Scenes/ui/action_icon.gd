class_name ActionIcon
extends Control
## 操作（入力アクション）のアイコン。今使っている入力機器（[code]InputDevice[/code]）に合わせて、
## どれも黒いボタンで、キーボードは白い文字、コントローラーの顔ボタンは色付きの文字（記号）で描く。機器が変わると描き直す。
## 使う側は [member action] にアクション名を入れて置くだけでよい

## アイコンにする入力アクションの名前（project.godot の入力設定の名前）
@export var action: StringName = &"":
	set(value):
		action = value
		update_size()

## アイコンの高さ（ピクセル）。丸いボタンはこの大きさの円になる
const ICON_SIZE: float = 43.0
## 文字の大きさ
const FONT_SIZE: int = 25
## キーや肩ボタンの角の丸み（ピクセル）と、文字の左右の余白（ピクセル）
const CORNER_RADIUS: int = 8
const TEXT_PADDING: float = 12.0
## PlayStation の記号（×○□△）の線の太さ（ピクセル）と、ボタンに対する記号の大きさの割合
const SYMBOL_WIDTH: float = 4.0
const SYMBOL_SCALE: float = 0.28
## □ は形が大きく見えるので、ほかの記号よりこの割合だけ小さく描く
const SQUARE_SCALE: float = 0.75
## △ の高さの半分を、横幅の半分に対してこの割合にする（正三角形に近い形）
const TRIANGLE_HEIGHT_SCALE: float = 0.875

## ボタンの色（キーボードのキーも、コントローラーのボタンも同じ黒）
const BUTTON_COLOR := Color(0.06, 0.06, 0.08)
## 色の決まっていない文字（キーボードのキー・肩ボタン・十字キーなど）の色
const TEXT_COLOR := Color(0.95, 0.95, 1.0)
## ボタンのふちの色。暗い背景でも黒いボタンの形が見えるように明るくする
const BORDER_COLOR := Color(0.75, 0.78, 0.85, 0.8)
## ふちの太さ（ピクセル）
const BORDER_WIDTH: float = 2.5
## スティックの頭（倒している向きに寄せて描く丸）の色、大きさ（土台に対する割合）、寄せる量（土台の半径に対する割合）
const STICK_HEAD_COLOR := Color(0.3, 0.32, 0.38)
const STICK_HEAD_SCALE: float = 0.6
const STICK_TILT: float = 0.35
## スティックの軸の番号。0, 1 が左スティック、2, 3 が右スティック（それより後ろはトリガー）
const LEFT_STICK_AXES: Array[int] = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
const RIGHT_STICK_AXES: Array[int] = [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]

## 顔ボタン（右手の 4 つ）の文字と、その文字の色。ボタン番号 → [文字, 色]。
## ボタン番号は Godot の決まりで 0=下、1=右、2=左、3=上
const XBOX_FACE := {
	0: ["A", Color(0.45, 0.85, 0.3)],
	1: ["B", Color(1.0, 0.35, 0.3)],
	2: ["X", Color(0.35, 0.6, 1.0)],
	3: ["Y", Color(1.0, 0.8, 0.2)],
}
## Switch のボタンは文字が白いので、すべて白にする
const NINTENDO_FACE := {
	0: ["B", TEXT_COLOR],
	1: ["A", TEXT_COLOR],
	2: ["Y", TEXT_COLOR],
	3: ["X", TEXT_COLOR],
}
## PlayStation の顔ボタンの記号の色。0=×、1=○、2=□、3=△
const PLAYSTATION_FACE_COLORS := {
	0: Color(0.5, 0.65, 1.0),
	1: Color(1.0, 0.4, 0.4),
	2: Color(0.95, 0.55, 0.85),
	3: Color(0.3, 0.85, 0.7),
}

## 顔ボタン以外のボタンの文字。ボタン番号 → 文字
const XBOX_OTHER := {4: "View", 6: "Menu", 7: "LS", 8: "RS", 9: "LB", 10: "RB"}
const PLAYSTATION_OTHER := {4: "Share", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1"}
const NINTENDO_OTHER := {4: "−", 6: "+", 7: "LS", 8: "RS", 9: "L", 10: "R"}
## 十字キーの文字（どのコントローラーでも同じ）
const DPAD_LABELS := {11: "↑", 12: "↓", 13: "←", 14: "→"}

const FACE_BUTTON_COUNT: int = 4


func _ready() -> void:
	InputDevice.changed.connect(_on_device_changed)
	update_size()


func _draw() -> void:
	var input := InputDevice.get_action_input(action)
	if input is InputEventKey:
		draw_text_button(get_key_text(input))
	elif input is InputEventJoypadButton:
		draw_pad_button(input.button_index)
	elif input is InputEventJoypadMotion:
		draw_stick(input.axis, input.axis_value)


## キーやボタンに書く文字に合わせて、アイコンの大きさを決める
func update_size() -> void:
	if not is_inside_tree():
		return
	var width := ICON_SIZE
	var text := get_button_text()
	if text != "":
		width = maxf(ICON_SIZE, get_text_width(text) + TEXT_PADDING * 2.0)
	custom_minimum_size = Vector2(width, ICON_SIZE)
	size = custom_minimum_size
	queue_redraw()


## 角丸の四角いボタン（キーボードのキー・肩ボタンなど）の文字。丸いボタンなら空
func get_button_text() -> String:
	var input := InputDevice.get_action_input(action)
	if input is InputEventKey:
		return get_key_text(input)
	if input is InputEventJoypadButton and input.button_index >= FACE_BUTTON_COUNT:
		return get_other_button_text(input.button_index)
	return ""


func get_key_text(key: InputEventKey) -> String:
	var keycode := key.keycode
	if keycode == KEY_NONE:
		keycode = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
	return OS.get_keycode_string(keycode)


func get_other_button_text(button_index: int) -> String:
	if DPAD_LABELS.has(button_index):
		return DPAD_LABELS[button_index]
	var labels: Dictionary = XBOX_OTHER
	match InputDevice.current:
		InputDevice.Type.PLAYSTATION:
			labels = PLAYSTATION_OTHER
		InputDevice.Type.NINTENDO:
			labels = NINTENDO_OTHER
	return labels.get(button_index, "?")


func draw_pad_button(button_index: int) -> void:
	if button_index >= FACE_BUTTON_COUNT:
		draw_text_button(get_other_button_text(button_index))
		return

	var center := size / 2.0
	var radius := ICON_SIZE / 2.0
	match InputDevice.current:
		InputDevice.Type.PLAYSTATION:
			draw_round_button(center, radius)
			draw_playstation_symbol(button_index, center, radius * SYMBOL_SCALE * 2.0)
		_:
			var face: Dictionary = NINTENDO_FACE if InputDevice.current == InputDevice.Type.NINTENDO else XBOX_FACE
			var style: Array = face[button_index]
			draw_round_button(center, radius)
			draw_centered_text(style[0], style[1])


## 丸い黒いボタンを、明るいふちつきで描く
func draw_round_button(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, BORDER_COLOR, true, -1.0, true)
	draw_circle(center, radius - BORDER_WIDTH, BUTTON_COLOR, true, -1.0, true)


## スティックを描く。土台の丸の上に、倒す向き（[param axis] と [param axis_value] の符号）へ寄せた頭を描き、
## 頭に左右どちらのスティックかを書く（L / R）
func draw_stick(axis: int, axis_value: float) -> void:
	var is_left := axis in LEFT_STICK_AXES
	if not is_left and not axis in RIGHT_STICK_AXES:
		draw_text_button("?")
		return

	var center := size / 2.0
	var radius := ICON_SIZE / 2.0
	var direction := Vector2(signf(axis_value), 0) if axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] \
			else Vector2(0, signf(axis_value))
	var head_center := center + direction * radius * STICK_TILT
	draw_round_button(center, radius)
	draw_circle(head_center, radius * STICK_HEAD_SCALE, STICK_HEAD_COLOR, true, -1.0, true)
	draw_centered_text("L" if is_left else "R", TEXT_COLOR, head_center - center)


## PlayStation の記号を描く。[param half] は記号の中心から端までの長さ
func draw_playstation_symbol(button_index: int, center: Vector2, half: float) -> void:
	var color: Color = PLAYSTATION_FACE_COLORS[button_index]
	match button_index:
		0:
			draw_line(center + Vector2(-half, -half), center + Vector2(half, half), color, SYMBOL_WIDTH, true)
			draw_line(center + Vector2(-half, half), center + Vector2(half, -half), color, SYMBOL_WIDTH, true)
		1:
			draw_arc(center, half, 0.0, TAU, 24, color, SYMBOL_WIDTH, true)
		2:
			half *= SQUARE_SCALE
			var corners := PackedVector2Array([
				center + Vector2(-half, -half), center + Vector2(half, -half),
				center + Vector2(half, half), center + Vector2(-half, half), center + Vector2(-half, -half),
			])
			draw_polyline(corners, color, SYMBOL_WIDTH, true)
		3:
			# 上の角と下の辺を中心から同じ距離にして、ボタンの真ん中にくるようにする
			var height := half * TRIANGLE_HEIGHT_SCALE
			var top := center + Vector2(0, -height)
			var right := center + Vector2(half, height)
			var left := center + Vector2(-half, height)
			draw_polyline(PackedVector2Array([top, right, left, top]), color, SYMBOL_WIDTH, true)


## 角丸の黒い四角に、白い文字を書いたボタンを描く
func draw_text_button(text: String) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = BUTTON_COLOR
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_border_width_all(ceili(BORDER_WIDTH))
	box.border_color = BORDER_COLOR
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_centered_text(text, TEXT_COLOR)


## 文字をアイコンの真ん中に書く。[param offset] だけ真ん中からずらせる。
## 行の高さではなく、実際に描かれる文字の形（インク）の範囲で真ん中を合わせる。
## 行の高さで合わせると、大文字や記号は下にずれて見えるため
func draw_centered_text(text: String, color: Color, offset := Vector2.ZERO) -> void:
	var font := get_theme_default_font()
	var ink := get_ink_rect(text, font)
	var text_position := size / 2.0 - ink.get_center() + offset
	draw_string(font, text_position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


## [param text] を (0, 0) を基準線の左端として書いたとき、実際に色が付く範囲を返す
func get_ink_rect(text: String, font: Font) -> Rect2:
	var line := TextLine.new()
	line.add_string(text, font, FONT_SIZE)
	var ts := TextServerManager.get_primary_interface()
	var font_size := Vector2i(FONT_SIZE, 0)
	var ink := Rect2()
	var pen_x := 0.0
	var has_ink := false
	for glyph: Dictionary in ts.shaped_text_get_glyphs(line.get_rid()):
		var font_rid: RID = glyph["font_rid"]
		var index: int = glyph["index"]
		var glyph_size := ts.font_get_glyph_size(font_rid, font_size, index)
		if glyph_size != Vector2.ZERO:
			var glyph_rect := Rect2(Vector2(pen_x, 0) + glyph["offset"] + ts.font_get_glyph_offset(font_rid, font_size, index), glyph_size)
			ink = glyph_rect if not has_ink else ink.merge(glyph_rect)
			has_ink = true
		pen_x += glyph["advance"]
	if not has_ink:
		# 形がわからないときは、行の高さで合わせる
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		return Rect2(0, -font.get_ascent(FONT_SIZE), text_size.x, text_size.y)
	return ink


func get_text_width(text: String) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _on_device_changed(_device: InputDevice.Type) -> void:
	update_size()
