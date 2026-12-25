extends CanvasLayer

# Godot loads this node once, so changing islands keeps the session intact.
const PANEL_SIZE := Vector2(286, 34)
const BORDER := Color("493f50")
const GOLD := Color("f9c55f")
const TEXT := Color("f4eee4")
const CLOCK := Color("c9c4d2")

var panel := Control.new()
var background := StyleBoxFlat.new()
var recent: Array[int] = []
var total := 0
var started_ms := 0
var elapsed := 0
var on_right := false
var mod_hint := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	started_ms = Time.get_ticks_msec()
	background.bg_color = Color("19161ef5")
	background.border_color = BORDER
	background.set_border_width_all(2)
	background.set_corner_radius_all(3)
	background.corner_detail = 1
	background.anti_aliasing = false

	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = PANEL_SIZE
	panel.draw.connect(_draw_panel)
	add_child(panel)
	get_viewport().size_changed.connect(_place_panel)
	_place_panel()


func _place_panel() -> void:
	# The gap between the resource bar and the side tabs stays clear in-game.
	var room := (get_viewport().get_visible_rect().size - panel.size).max(Vector2.ZERO)
	var x := room.x - 86 if on_right else 24.0
	var y := 116.0 if on_right else 126.0
	panel.position = Vector2(clampf(x, 0.0, room.x), minf(y, room.y))


func show_mod_hint(rate: int, harvest_rate := 0) -> void:
	mod_hint = "F1  Menu" if rate or harvest_rate else "F1  Mod menu"
	if rate:
		mod_hint += "   ·   Auto %d/s" % rate
	if harvest_rate:
		mod_hint += "   ·   Harvest %d/s" % harvest_rate
	var width := ThemeDB.fallback_font.get_string_size(mod_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	panel.size.x = PANEL_SIZE.x + maxf(122.0, ceilf(width) + 26.0)
	_place_panel()
	panel.queue_redraw()


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.canceled:
			total += 1
			recent.append(Time.get_ticks_msec())
			panel.queue_redraw()
	elif event is InputEventKey and event.keycode == KEY_F8 and event.pressed and not event.echo:
		if event.ctrl_pressed:
			started_ms = Time.get_ticks_msec()
			elapsed = 0
			total = 0
			recent.clear()
			panel.queue_redraw()
		elif event.shift_pressed:
			on_right = not on_right
			_place_panel()
		elif not event.alt_pressed and not event.meta_pressed:
			visible = not visible


func _process(_delta: float) -> void:
	# Wall-clock time keeps the last-second count independent of frame rate.
	var now := Time.get_ticks_msec()
	var previous := recent.size()
	while not recent.is_empty() and now - recent[0] >= 1000:
		recent.pop_front()
	var seconds := (now - started_ms) / 1000
	if elapsed != seconds or recent.size() != previous:
		elapsed = seconds
		panel.queue_redraw()
	if visible:
		var hovered := panel.get_rect().has_point(panel.get_global_mouse_position())
		panel.modulate.a = 0.25 if hovered else 1.0


func _draw_panel() -> void:
	panel.draw_style_box(background, Rect2(Vector2.ZERO, panel.size))
	var timer := "%02d:%02d:%02d" % [elapsed / 3600, elapsed / 60 % 60, elapsed % 60]
	_draw_stat(4, 88, "%d clicks/s" % recent.size(), GOLD)
	_draw_stat(98, 90, "1 click" if total == 1 else "%d clicks" % total, TEXT)
	_draw_stat(194, 88, timer, CLOCK)
	if not mod_hint.is_empty():
		panel.draw_rect(Rect2(286, 7, 2, 20), BORDER)
		_draw_stat(288, int(panel.size.x) - 290, mod_hint, GOLD)
	for x in [95, 191]:
		panel.draw_rect(Rect2(x - 2, 15, 4, 4), BORDER)
		panel.draw_rect(Rect2(x - 1, 14, 2, 6), BORDER)
		panel.draw_rect(Rect2(x - 3, 16, 6, 2), BORDER)
		panel.draw_rect(Rect2(x - 1, 16, 2, 2), GOLD)


func _draw_stat(x: int, width: int, value: String, color: Color) -> void:
	panel.draw_string(ThemeDB.fallback_font, Vector2(x, 22), value, HORIZONTAL_ALIGNMENT_CENTER, width, 14, color)
