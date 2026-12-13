class_name ActionIcon
extends Control
## 操作（入力アクション）のアイコン。今使っている入力機器（[code]InputDevice[/code]）に合わせて、
## キーボードならキーの形、コントローラーなら色付きのボタンを描く。機器が変わると描き直す。
## 使う側は [member action] にアクション名を入れて置くだけでよい

## アイコンにする入力アクションの名前（project.godot の入力設定の名前）
@export var action: StringName = &"":
	set(value):
		action = value
		update_size()

## アイコンの高さ（ピクセル）。丸いボタンはこの大きさの円になる
const ICON_SIZE: float = 26.0
## 文字の大きさ
const FONT_SIZE: int = 15
## キーや肩ボタンの角の丸み（ピクセル）と、文字の左右の余白（ピクセル）
const CORNER_RADIUS: int = 5
const TEXT_PADDING: float = 7.0
## PlayStation の記号（×○□△）の線の太さ（ピクセル）と、ボタンに対する記号の大きさの割合
const SYMBOL_WIDTH: float = 2.5
const SYMBOL_SCALE: float = 0.28

## キーボードのキーの色
const KEY_COLOR := Color(0.9, 0.92, 0.95)
const KEY_TEXT_COLOR := Color(0.1, 0.1, 0.15)
## コントローラーの、色のないボタン（肩ボタン・十字キーなど）の色
const PAD_BUTTON_COLOR := Color(0.18, 0.2, 0.25)
const PAD_TEXT_COLOR := Color(0.95, 0.95, 1.0)
## ボタンのふちの色（暗い背景でも形が見えるように）
const OUTLINE_COLOR := Color(0, 0, 0, 0.6)
## スティックの頭（倒している向きに寄せて描く丸）の色、大きさ（土台に対する割合）、寄せる量（土台の半径に対する割合）
const STICK_HEAD_COLOR := Color(0.55, 0.58, 0.65)
const STICK_HEAD_SCALE: float = 0.6
const STICK_TILT: float = 0.35
## スティックの軸の番号。0, 1 が左スティック、2, 3 が右スティック（それより後ろはトリガー）
const LEFT_STICK_AXES: Array[int] = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
const RIGHT_STICK_AXES: Array[int] = [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]

## 顔ボタン（右手の 4 つ）の見た目。ボタン番号 → [文字, 色]。
## ボタン番号は Godot の決まりで 0=下、1=右、2=左、3=上
const XBOX_FACE := {
	0: ["A", Color(0.36, 0.75, 0.25)],
	1: ["B", Color(0.86, 0.25, 0.22)],
	2: ["X", Color(0.2, 0.5, 0.95)],
	3: ["Y", Color(0.95, 0.75, 0.15)],
}
const NINTENDO_FACE := {
	0: ["B", Color(0.95, 0.75, 0.15)],
	1: ["A", Color(0.86, 0.25, 0.22)],
	2: ["Y", Color(0.36, 0.75, 0.25)],
	3: ["X", Color(0.2, 0.5, 0.95)],
}
## PlayStation の顔ボタンの記号の色（ボタン自体は黒）。0=×、1=○、2=□、3=△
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
		draw_text_button(get_key_text(input), KEY_COLOR, KEY_TEXT_COLOR)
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
		draw_text_button(get_other_button_text(button_index), PAD_BUTTON_COLOR, PAD_TEXT_COLOR)
		return

	var center := size / 2.0
	var radius := ICON_SIZE / 2.0
	match InputDevice.current:
		InputDevice.Type.PLAYSTATION:
			draw_circle(center, radius, OUTLINE_COLOR, true, -1.0, true)
			draw_circle(center, radius - 1.0, PAD_BUTTON_COLOR, true, -1.0, true)
			draw_playstation_symbol(button_index, center, radius * SYMBOL_SCALE * 2.0)
		_:
			var face: Dictionary = NINTENDO_FACE if InputDevice.current == InputDevice.Type.NINTENDO else XBOX_FACE
			var style: Array = face[button_index]
			draw_circle(center, radius, OUTLINE_COLOR, true, -1.0, true)
			draw_circle(center, radius - 1.0, style[1], true, -1.0, true)
			draw_centered_text(style[0], PAD_TEXT_COLOR)


## スティックを描く。土台の丸の上に、倒す向き（[param axis] と [param axis_value] の符号）へ寄せた頭を描き、
## 頭に左右どちらのスティックかを書く（L / R）
func draw_stick(axis: int, axis_value: float) -> void:
	var is_left := axis in LEFT_STICK_AXES
	if not is_left and not axis in RIGHT_STICK_AXES:
		draw_text_button("?", PAD_BUTTON_COLOR, PAD_TEXT_COLOR)
		return

	var center := size / 2.0
	var radius := ICON_SIZE / 2.0
	var direction := Vector2(signf(axis_value), 0) if axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] \
			else Vector2(0, signf(axis_value))
	var head_center := center + direction * radius * STICK_TILT
	draw_circle(center, radius, OUTLINE_COLOR, true, -1.0, true)
	draw_circle(center, radius - 1.0, PAD_BUTTON_COLOR, true, -1.0, true)
	draw_circle(head_center, radius * STICK_HEAD_SCALE, STICK_HEAD_COLOR, true, -1.0, true)
	draw_centered_text("L" if is_left else "R", PAD_TEXT_COLOR, head_center - center)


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
			var corners := PackedVector2Array([
				center + Vector2(-half, -half), center + Vector2(half, -half),
				center + Vector2(half, half), center + Vector2(-half, half), center + Vector2(-half, -half),
			])
			draw_polyline(corners, color, SYMBOL_WIDTH, true)
		3:
			var top := center + Vector2(0, -half)
			var right := center + Vector2(half, half * 0.75)
			var left := center + Vector2(-half, half * 0.75)
			draw_polyline(PackedVector2Array([top, right, left, top]), color, SYMBOL_WIDTH, true)


## 角丸の四角に文字を書いたボタンを描く
func draw_text_button(text: String, color: Color, text_color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_border_width_all(1)
	box.border_color = OUTLINE_COLOR
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_centered_text(text, text_color)


## 文字をアイコンの真ん中に書く。[param offset] だけ真ん中からずらせる。
## 行の高さではなく、実際に描かれる文字の形（インク）の範囲で真ん中を合わせる。
## 行の高さで合わせると、大文字や記号は下にずれて見えるため
func draw_centered_text(text: String, color: Color, offset := Vector2.ZERO) -> void:
	var font := get_theme_default_font()
	var ink := get_ink_rect(text, font)
	# 基準線より下にはみ出す部分（Space の p など）は数えない。数えると文字全体が上に寄って見える
	ink.end.y = minf(ink.end.y, 0.0)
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
