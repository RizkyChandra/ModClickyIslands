extends Node

# Controls that only apply while an island is loaded.
const MAX_STOCK := 999999999
const MIN_ZOOM := 1.0
const MAX_ZOOM := 16.0

var owner_mod
var original_costs := {}
var protected_stock := {}
var stock_source: Node
var harvest_elapsed := 0.0
var next_target := 0
var targets: Array = []
var refresh_elapsed := 1.0


func _ready() -> void:
	owner_mod = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 100
	SignalBus.level_ready.connect(_island_changed)
	SignalBus.island_leaving.connect(_island_changed)


func _island_changed() -> void:
	_track_stock(null)
	targets.clear()
	refresh_elapsed = 1.0
	harvest_elapsed = 0.0
	next_target = 0


func manager() -> Node:
	if not (get_tree().current_scene is LevelBase) or not GameState.level_active:
		return null
	if GameState.is_restoring or not GameState.current_stage:
		return null
	return GameState.stock_manager


func apply_options() -> void:
	var opts: Dictionary = owner_mod.options
	_set_build_costs(opts.free_build)
	_track_stock(manager() if opts.infinite else null)
	harvest_elapsed = 0.0
	refresh_elapsed = 1.0
	if not opts.zoom and manager():
		var camera = _camera(true)
		if camera:
			camera.zoom = Vector2.ONE * clampf(camera.zoom.x, 2.0, 8.0)


func set_stock(item: int, quantity: float) -> bool:
	var stock = manager()
	if not stock or not stock.stock.has(item) or not is_finite(quantity) or quantity < 0 or quantity > MAX_STOCK:
		return false
	var difference: float = quantity - stock.get_stock(item)
	if not is_zero_approx(difference):
		stock.add_to_stock(item, difference)
	if stock == stock_source:
		protected_stock[item] = stock.get_stock(item)
	return true


func _track_stock(stock: Node) -> void:
	if is_instance_valid(stock_source):
		if stock_source == stock:
			return
		stock_source.single_stock_added.disconnect(_on_gain)
	stock_source = stock
	protected_stock.clear()
	if stock:
		protected_stock = stock.stock.duplicate()
		stock.single_stock_added.connect(_on_gain)


func _on_gain(item: int, amount: float) -> void:
	# Preserve gains even when an expense occurs in the same physics tick.
	protected_stock[item] = protected_stock.get(item, 0.0) + amount


func protect_balances() -> void:
	if not is_instance_valid(stock_source):
		return
	var changed := false
	var balances: Dictionary = stock_source.stock
	for item in protected_stock:
		if balances[item] < protected_stock[item]:
			# Reimburse without emitting a second production or discovery event.
			balances[item] = protected_stock[item]
			changed = true
		else:
			protected_stock[item] = balances[item]
	if changed:
		stock_source._refresh_calculated_food()
		stock_source._emit_stock = true


func _set_build_costs(enabled: bool) -> void:
	if enabled == (not original_costs.is_empty()):
		return
	if enabled:
		var provider = GameResources.structures_resource_provider
		for key in provider.get_all_resource_ids():
			var resource = provider.get_resource(key)
			if not resource is StructureResource:
				continue
			var config = resource.get_config(BuildStockRequirementStructureConfig)
			if config and not config.required_cost.is_empty():
				original_costs[config] = config.required_cost.duplicate()
				config.required_cost.clear()
	else:
		for config in original_costs:
			config.required_cost.assign(original_costs[config])
		original_costs.clear()
	var stock = manager()
	if stock:
		stock._emit_stock = true
		var preview = GameState.player_controller.current_build_preview
		if is_instance_valid(preview):
			preview._clear_hover_stock()
			preview.required_stock_control.modulate = Color.WHITE
			preview._generate_required_stock()
			preview._hover_stock()


func _camera(allow_paused := false) -> Camera2D:
	var player = GameState.player_controller
	if not is_instance_valid(player):
		return null
	var controller = player.get_node_or_null("CameraController")
	if not controller or (not allow_paused and not controller.can_process()):
		return null
	if not controller.is_processing_unhandled_input():
		return null
	return controller.camera if controller.camera.is_current() else null


func _input(event: InputEvent) -> void:
	if not owner_mod.options.zoom or not event.is_pressed() or event.is_echo():
		return
	var step := 0.0
	if event.is_action_pressed("zoom_in"):
		step = 0.5
	elif event.is_action_pressed("zoom_out"):
		step = -0.5
	else:
		return
	if not manager() or get_viewport().gui_get_hovered_control() or get_tree().get_first_node_in_group("modal"):
		return
	var camera := _camera()
	if camera:
		camera.zoom = Vector2.ONE * clampf(camera.zoom.x + step, MIN_ZOOM, MAX_ZOOM)
		get_viewport().set_input_as_handled()


func harvest_config(tile: Vector2i) -> Resource:
	# get_structure excludes unrevealed tiles. Only use resource producers
	# that accept native auto-clicks and consume no ingredients.
	var structure = GameState.coords.get_structure(tile)
	if not is_instance_valid(structure) or structure.is_queued_for_deletion():
		return null
	if not structure.structure_resource.accessibility_auto_click:
		return null
	var config = structure.get_config(StockProduceStructureConfig)
	if not config or config.produce.is_empty() or not config.cost.is_empty():
		return null
	if not is_instance_valid(structure.get_resolver(StockProduceStructureResolver)):
		return null
	return config


func _valid_target(tile: Vector2i) -> bool:
	var config = harvest_config(tile)
	var wanted: int = owner_mod.options.target
	return config != null and (wanted == 0 or config.produce.has(wanted))


func _harvest(seconds: float) -> void:
	var idle = owner_mod.idle
	if not is_instance_valid(idle) or not idle.get_parent().can_process() or idle.get_parent().current_state != idle:
		return
	if GameState.pause_work or GameState.is_in_scarecrow_mode or get_tree().get_first_node_in_group("modal"):
		return
	refresh_elapsed += seconds
	if refresh_elapsed >= 1.0:
		refresh_elapsed = 0.0
		targets.clear()
		for tile in GameState.coords.structs:
			if _valid_target(tile):
				targets.append(tile)
	if targets.is_empty():
		return
	harvest_elapsed += seconds
	var period := 1.0 / float(owner_mod.options.harvest_rate)
	if harvest_elapsed + 0.000001 < period:
		return
	harvest_elapsed = maxf(0, harvest_elapsed - period)
	var tile: Vector2i = targets[next_target % targets.size()]
	next_target += 1
	if _valid_target(tile):
		GameState.coords.get_structure(tile).request_primary_interact()


func _physics_process(delta: float) -> void:
	var opts: Dictionary = owner_mod.options
	if not opts.infinite and not opts.harvest:
		return
	var stock = manager()
	if not stock:
		return
	if opts.infinite:
		_track_stock(stock)
		protect_balances()
	if opts.harvest and Engine.time_scale > 0:
		_harvest(delta / Engine.time_scale)
