class_name HPGauge
extends Control
## 枠つきの HP バーと、その右横の HP の数字。
## バーの長さは一定で、[constant HP_PER_TICK] ごとに目盛りを入れる。最大 HP が増えると目盛りが細かくなる。
## ダメージを受けると、減った分をいったん黄色で残し、少し待ってからぎゅっと縮める。
## 使う側は高さを決めて置き、HP が変わるたびに [method set_hp] を呼ぶ

## バーの長さ（ピクセル）
const WIDTH: float = 320.0
## 今の HP のバーの色
const FILL_COLOR := Color(0.1, 0.8, 0.3)
## 減った分を残しておくバーの色
const DAMAGE_COLOR := Color(1.0, 0.85, 0.2)
## バーの空いているところの色
const BACKGROUND_COLOR := Color(0.05, 0.05, 0.08, 0.85)
## 枠の色と太さ（ピクセル）
const FRAME_COLOR := Color(0.85, 0.88, 0.95)
const FRAME_WIDTH: int = 2
## 目盛り 1 つあたりの HP。100 なら HP 100 ごとに区切る
const HP_PER_TICK: int = 100
## 目盛りの色と太さ（ピクセル）
const TICK_COLOR := Color(0.05, 0.05, 0.08, 0.7)
const TICK_WIDTH: float = 2.0
## 目盛りの間がこれより狭くなったら目盛りを描かない（ピクセル）。細かすぎてつぶれるため
const MIN_TICK_SPACING: float = 4.0
## 減った分を黄色で残しておく時間（秒）
const DAMAGE_HOLD_TIME: float = 2.0
## 黄色の分を縮めるのにかける時間（秒）。最初に一気に縮み、最後はじわっとゆっくり追いつく
const DAMAGE_DRAIN_DURATION: float = 1.0
## HP の数字の文字の大きさと、バーの右端からのすき間（ピクセル）
const LABEL_FONT_SIZE: int = 18
const LABEL_GAP: float = 10.0

var damage_bar: ProgressBar
var fill_bar: ProgressBar
var ticks: Control
var hp_label: Label
var drain_tween: Tween


func _ready() -> void:
	size.x = WIDTH
	damage_bar = make_bar(DAMAGE_COLOR, make_box(BACKGROUND_COLOR))
	fill_bar = make_bar(FILL_COLOR, StyleBoxEmpty.new())

	# 目盛りはバーの上、枠の下に描く
	ticks = Control.new()
	ticks.set_anchors_preset(Control.PRESET_FULL_RECT)
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticks.draw.connect(draw_ticks)
	add_child(ticks)

	var frame := Panel.new()
	var frame_box := make_box(Color.TRANSPARENT)
	frame_box.draw_center = false
	frame_box.set_border_width_all(FRAME_WIDTH)
	frame_box.border_color = FRAME_COLOR
	frame.add_theme_stylebox_override("panel", frame_box)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	hp_label = Label.new()
	hp_label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	hp_label.text = "HP 0 / 0"
	add_child(hp_label)
	# 文字の高さはバーより高いので、真ん中どうしがそろうように上へずらす
	var label_height := hp_label.get_combined_minimum_size().y
	hp_label.position = Vector2(size.x + LABEL_GAP, (size.y - label_height) / 2.0).round()


## HP を表示する。減ったときは減った分を黄色で残してから縮め、増えたときはすぐに合わせる
func set_hp(hp: int, max_hp: int) -> void:
	var was_damaged := hp < fill_bar.value and max_hp == fill_bar.max_value
	fill_bar.max_value = max_hp
	damage_bar.max_value = max_hp
	fill_bar.value = hp
	hp_label.text = "HP %d / %d" % [hp, max_hp]
	ticks.queue_redraw()

	if drain_tween != null:
		drain_tween.kill()
	if not was_damaged:
		damage_bar.value = hp
		return
	# 黄色の分は、待ってからぎゅっと縮める。待っている間にまた減ったら、待ち時間をやり直す
	drain_tween = create_tween()
	drain_tween.tween_interval(DAMAGE_HOLD_TIME)
	drain_tween.tween_property(damage_bar, "value", float(hp), DAMAGE_DRAIN_DURATION) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## [constant HP_PER_TICK] ごとの区切りに縦線を描く（両端は枠があるので描かない）。
## 最大 HP が割り切れないときは、最後の区切りが短くなる
func draw_ticks() -> void:
	var max_hp := int(fill_bar.max_value)
	if max_hp <= 0:
		return
	var spacing := size.x / max_hp * HP_PER_TICK
	if spacing < MIN_TICK_SPACING:
		return
	for tick_hp in range(HP_PER_TICK, max_hp, HP_PER_TICK):
		var x := roundf(size.x * tick_hp / max_hp)
		ticks.draw_line(Vector2(x, 0), Vector2(x, size.y), TICK_COLOR, TICK_WIDTH)


func make_bar(fill_color: Color, background: StyleBox) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.step = 0.0
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", make_box(fill_color))
	add_child(bar)
	return bar


func make_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box
