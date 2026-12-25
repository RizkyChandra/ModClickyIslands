extends CanvasLayer

const SETTINGS := "user://islands_mod.cfg"
const DEFAULTS := {
	"auto": false, "rate": 2, "speed": 1.0, "click": 1,
	"production": 1, "crt": false, "backup": true,
	"free_build": false, "infinite": false, "zoom": false, "shake": false,
	"harvest": false, "harvest_rate": 2, "target": 0,
}
const CHOICES := {
	"auto": [false, true],
	"rate": [1, 2, 5, 10, 15, 20],
	"speed": [0.5, 1.0, 2.0, 3.0, 5.0, 10.0],
	"click": [1, 2, 3, 5, 10],
	"production": [1, 2, 3, 5, 10],
	"crt": [false, true],
	"backup": [false, true],
	"free_build": [false, true], "infinite": [false, true],
	"zoom": [false, true], "shake": [false, true],
	"harvest": [false, true], "harvest_rate": [1, 2, 5, 10, 15, 20],
}
const GAME_KEYS := {"auto": "enable_auto_click", "crt": "disable_crt_shader", "shake": "disable_camera_shake"}

var options := DEFAULTS.duplicate()
var menu
var backups
var tools
var idle: Node
var rate_adjusted := false
var primary_depth := 0
var was_paused := false
var config_error := ""


func _ready() -> void:
	if not OS.get_user_data_dir().ends_with("/Karrot Games/Clicky Islands Mod") or GodotSteam.steam_initialized:
		push_error("The local profile is inactive. The mod cannot start.")
		get_tree().quit(1)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 125
	var directory: String = get_script().resource_path.get_base_dir()
	backups = load(directory.path_join("backups.gd")).new()
	if not backups.install_pending():
		# Preserve the active profile and quarantine the failed request.
		DirAccess.rename_absolute(backups.PENDING, "user://mod_failed.bin")
		config_error = backups.error
	tools = load(directory.path_join("island_tools.gd")).new()
	add_child(tools)
	menu = load(directory.path_join("menu.gd")).new()
	menu.changed.connect(set_option)
	menu.closed.connect(close_menu)
	menu.reset_requested.connect(reset_options)
	add_child(menu)
	menu.hide()
	_load_options()
	tools.apply_options()
	SaveManager.saving.connect(tools.protect_balances)
	GameSettings.settings_changed.connect(_sync_game_settings)
	SaveManager.saving.connect(_after_save, CONNECT_DEFERRED)
	get_tree().node_added.connect(_on_node_added)
	SignalBus.stock_produce_click.connect(_on_produced)
	_after_save()


func _load_options() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		for key in options:
			var value = cfg.get_value("mod", key, DEFAULTS[key])
			if valid_option(key, value):
				options[key] = value
	_sync_game_settings()
	Engine.time_scale = options.speed


func _sync_game_settings() -> void:
	# C and the built-in settings window can also change these switches.
	for key in GAME_KEYS:
		options[key] = GameSettings.get_setting("misc", GAME_KEYS[key], false)
	_refresh()


func valid_option(key: String, value: Variant) -> bool:
	if key == "target":
		return value is int and (value == 0 or GameResources.stock_item_types.has(value))
	return CHOICES.has(key) and value in CHOICES[key]


func set_option(key: String, value: Variant) -> void:
	if not valid_option(key, value):
		return
	options[key] = value
	if key in GAME_KEYS:
		GameSettings.set_setting("misc", GAME_KEYS[key], value)
		return
	if key in ["free_build", "infinite", "zoom", "harvest", "target", "harvest_rate"]:
		tools.apply_options()
	if key == "speed":
		Engine.time_scale = value
	if key == "backup" and value:
		_after_save()
	_persist()


func reset_options() -> void:
	options = DEFAULTS.duplicate()
	tools.apply_options()
	Engine.time_scale = options.speed
	for key in GAME_KEYS:
		GameSettings.set_setting("misc", GAME_KEYS[key], DEFAULTS[key])
	_after_save()
	_persist()


func _persist() -> void:
	var cfg := ConfigFile.new()
	for key in options:
		if key not in GAME_KEYS:
			cfg.set_value("mod", key, options[key])
	config_error = "" if cfg.save(SETTINGS) == OK else "Could not save settings."
	_refresh()


func _after_save() -> void:
	if options.backup:
		backups.capture()
		_refresh()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F1 or (menu.visible and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if menu.visible:
			if not menu.cancel_confirmation():
				close_menu()
		else:
			# A release during the pause won't reach the island controller.
			if is_instance_valid(idle) and idle.is_holding:
				idle._handle_release()
				idle.is_holding = false
				SignalBus.player_release.emit()
			was_paused = get_tree().paused
			get_tree().paused = true
			ClickyStats.panel.hide()
			menu.show()
			menu.opened()
			_refresh()


func replace_save(path: String) -> void:
	if not menu.visible or not backups.stage(path):
		_refresh()
		return
	if tools.manager():
		SaveManager.request_save()
	GameState.level_active = false
	get_tree().quit()


func close_menu() -> void:
	if menu.visible:
		menu.hide()
		ClickyStats.panel.show()
		get_tree().paused = was_paused


func _refresh() -> void:
	ClickyStats.show_mod_hint(options.rate if options.auto else 0, options.harvest_rate if options.harvest else 0)
	if menu.visible:
		var warning: String = config_error if not config_error.is_empty() else backups.error
		menu.refresh(options, backups.count, warning)


func _on_node_added(node: Node) -> void:
	if node.name == &"Idle" and node.has_method("_handle_hold") and "base_target_hold_time" in node:
		idle = node
		rate_adjusted = false
	if node.has_signal("primary_interacted") and node.has_signal("unit_interacted"):
		# Connect before the production resolver, then after its _ready.
		# The game emits stock_produce_click for workers as well as players.
		node.primary_interacted.connect(_begin_primary)
		node.ready.connect(_structure_ready.bind(node), CONNECT_ONE_SHOT)


func _structure_ready(structure: Node) -> void:
	structure.primary_interacted.connect(_end_primary)


func _begin_primary() -> void:
	primary_depth += 1


func _end_primary() -> void:
	primary_depth = maxi(0, primary_depth - 1)


func _on_produced(item: int, amount: float) -> void:
	var multiplier: int = options.production
	if primary_depth > 0:
		multiplier *= options.click
	if multiplier <= 1 or amount <= 0 or GameState.is_restoring or not GameState.level_active:
		return
	var stock = GameState.stock_manager
	if is_instance_valid(stock):
		# add_to_stock updates food totals and UI without a second production event.
		stock.add_to_stock(item, amount * (multiplier - 1))


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(idle) or get_tree().paused:
		return
	if options.auto and idle.is_auto_holding:
		# Use the game's own hover, interaction and GUI checks. Its timer runs
		# in simulation seconds, while the rate chosen here is per real second.
		# Allow for rounding when the timer sums a whole number of physics ticks.
		idle.target_hold_time = Engine.time_scale / float(options.rate) - 0.000001
		rate_adjusted = true
	elif rate_adjusted:
		idle.target_hold_time = idle.base_target_hold_time / (1.0 + Buffs.get_buff("click_rate_percent") / 100.0)
		rate_adjusted = false
