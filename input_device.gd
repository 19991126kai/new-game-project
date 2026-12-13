extends Node
## 今プレイヤーが使っている入力機器（キーボードか、どの種類のコントローラーか）を見張る。
## オートロード（InputDevice）として 1 つだけ動く。操作の案内を出す側は
## [signal changed] を受けて表示を切り替え、[method get_action_input] で何を描くかを聞く。

## 使っている入力機器が変わったとき。[param device] は新しい機器
signal changed(device: Type)

## 入力機器の種類。コントローラーはボタンの名前と色の並びで分ける
enum Type { KEYBOARD, XBOX, PLAYSTATION, NINTENDO }

## コントローラーのスティックを、これより大きく倒したら「コントローラーを使っている」とみなす
const STICK_THRESHOLD: float = 0.5
## コントローラーの名前にこの文字が入っていたら PlayStation 配置とみなす（小文字で比べる）
const PLAYSTATION_NAME_HINTS: Array[String] = ["playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense"]
## コントローラーの名前にこの文字が入っていたら Nintendo 配置とみなす（小文字で比べる）
const NINTENDO_NAME_HINTS: Array[String] = ["nintendo", "switch", "pro controller", "joy-con"]

## 今使っている入力機器
var current: Type = Type.KEYBOARD


func _ready() -> void:
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		current = detect_gamepad_type(pads[0])


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		set_current(Type.KEYBOARD)
	elif event is InputEventJoypadButton:
		set_current(detect_gamepad_type(event.device))
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_THRESHOLD:
		set_current(detect_gamepad_type(event.device))


## 今の機器で [param action] を操作するのに使うキーかボタンを返す。
## キーボードなら [InputEventKey]、コントローラーならスティック（[InputEventJoypadMotion]）を優先し、
## なければ [InputEventJoypadButton]。見つからなければ null
func get_action_input(action: StringName) -> InputEvent:
	var button: InputEvent = null
	for event in InputMap.action_get_events(action):
		if current == Type.KEYBOARD:
			if event is InputEventKey:
				return event
		elif event is InputEventJoypadMotion:
			return event
		elif event is InputEventJoypadButton and button == null:
			button = event
	return button


func set_current(device: Type) -> void:
	if device == current:
		return
	current = device
	changed.emit(current)


func detect_gamepad_type(device_id: int) -> Type:
	var joy_name := Input.get_joy_name(device_id).to_lower()
	for hint in PLAYSTATION_NAME_HINTS:
		if hint in joy_name:
			return Type.PLAYSTATION
	for hint in NINTENDO_NAME_HINTS:
		if hint in joy_name:
			return Type.NINTENDO
	return Type.XBOX
