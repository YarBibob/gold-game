class_name DragScroll
extends ScrollContainer
## Список, який гортається пальцем будь-де по вмісту, а не лише за смужку скролу.
## Відпустив — список ще трохи їде за інерцією, як на телефоні.

const DEAD := 8.0          # поки палець не проїхав стільки, це ще натискання, а не гортання
const FRICTION := 7.0

var _down := false
var _dragging := false
var _last_y := 0.0
var _speed := 0.0
var _rest := 0.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	clip_contents = true


## Ловимо навіть ті дотики, що почалися на кнопці всередині списку.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var local := make_input_local(event)
	var inside := Rect2(Vector2.ZERO, size)
	if local is InputEventMouseButton and local.button_index == MOUSE_BUTTON_LEFT:
		if local.pressed:
			_down = inside.has_point(local.position)
			_dragging = false
			_last_y = local.position.y
			_rest = 0.0
			if _down:
				_speed = 0.0
		else:
			# Після гортання не даємо кнопці під пальцем спрацювати.
			if _dragging:
				get_viewport().set_input_as_handled()
			_down = false
			_dragging = false
	elif local is InputEventScreenTouch:
		if local.pressed:
			_down = inside.has_point(local.position)
			_dragging = false
			_last_y = local.position.y
			_rest = 0.0
			if _down:
				_speed = 0.0
		else:
			if _dragging:
				get_viewport().set_input_as_handled()
			_down = false
			_dragging = false
	elif _down and (local is InputEventMouseMotion or local is InputEventScreenDrag):
		var dy: float = local.position.y - _last_y
		_last_y = local.position.y
		if not _dragging and absf(dy) > DEAD:
			_dragging = true
		if _dragging:
			_scroll_by(-dy)
			_speed = -dy * 50.0


func _scroll_by(dy: float) -> void:
	var whole := dy + _rest
	var step := int(whole)
	_rest = whole - step
	scroll_vertical += step


func _process(delta: float) -> void:
	if _dragging or absf(_speed) < 1.0:
		return
	_scroll_by(_speed * delta)
	_speed = lerpf(_speed, 0.0, clampf(FRICTION * delta, 0.0, 1.0))
	var bar := get_v_scroll_bar()
	if scroll_vertical <= 0 or scroll_vertical >= int(bar.max_value - bar.page):
		_speed = 0.0
