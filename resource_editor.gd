extends RefCounted

var ui
var search: LineEdit
var items: ItemList
var selected := 1
var title: Label
var balance: Label
var amount: LineEdit
var increments: Array[Button] = []
var apply: Button
var target: Button
var icon: TextureRect
var available := {}
var english := TranslationServer.get_translation_object("en")


func build(menu: Control, page: Control) -> void:
	ui = menu
	var layout: HBoxContainer = ui._row_box(page, 24)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 322
	left.add_theme_constant_override("separation", 10)
	layout.add_child(left)
	search = ui._edit("Search resources…")
	search.clear_button_enabled = true
	search.text_changed.connect(populate)
	left.add_child(search)
	items = ui._list(284)
	items.item_selected.connect(_select)
	left.add_child(items)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	layout.add_child(right)
	ui._section(right, "RESOURCE EDITOR")
	var intro: HBoxContainer = ui._row_box(right, 12)
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	intro.add_child(icon)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_child(detail)
	title = ui._label("", 19, ui.TEXT)
	title.clip_text = true
	detail.add_child(title)
	balance = ui._label("", 14, ui.GOLD)
	detail.add_child(balance)
	right.add_child(ui._label("New amount", 14, ui.DIM))
	amount = ui._edit("0 – 999999999")
	amount.text_submitted.connect(func(_value): submit())
	right.add_child(amount)
	var row: HBoxContainer = ui._row_box(right)
	for step in [100, 1000]:
		var plus: Button = ui._button("+%d" % step)
		plus.custom_minimum_size.x = 76
		plus.pressed.connect(_increase.bind(step))
		increments.append(plus)
		row.add_child(plus)
	apply = ui._button("Apply")
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apply.pressed.connect(submit)
	row.add_child(apply)
	ui._section(right, "AUTO-HARVEST")
	target = ui._button("Set as harvest target")
	target.pressed.connect(_choose_target)
	right.add_child(target)
	right.add_child(ui._label("Set the harvest rate in Automation.", 13, ui.DIM))


func opened() -> void:
	var stock = ui.model.tools.manager()
	available.clear()
	if stock:
		for tile in GameState.coords.structs:
			var config = ui.model.tools.harvest_config(tile)
			if config:
				available.merge(config.produce)
	search.text = ""
	populate()


# Keep the mod in English without changing the game's language.
func item_name(item: Resource) -> String:
	var label := String(english.get_message(item.name)) if english else ""
	return item.id.capitalize() if label.is_empty() else label


func populate(query := "") -> void:
	items.clear()
	var index := 0
	for key in GameResources.stock_item_types:
		var item = GameResources.get_stock_item(key)
		var label := item_name(item)
		if not query.is_empty() and label.findn(query) == -1 and item.id.findn(query) == -1:
			continue
		var i := items.add_item(label, item.icon)
		items.set_item_metadata(i, key)
		if key == selected:
			index = i
	if items.item_count:
		items.select(index)
		items.ensure_current_is_visible()
		_select(index)
	else:
		inspect_item()


func _select(index: int) -> void:
	selected = items.get_item_metadata(index)
	inspect_item()


func inspect_item() -> void:
	var stock = ui.model.tools.manager()
	var item = GameResources.get_stock_item(selected) if items.item_count else null
	icon.texture = item.icon if item else null
	title.text = item_name(item) if item else "No matches"
	amount.editable = stock != null and item != null
	apply.disabled = not amount.editable
	for button in increments:
		button.disabled = not amount.editable
	if amount.editable:
		var value: float = stock.get_stock(selected)
		balance.text = "In stock    " + str(value)
		amount.text = str(value)
	else:
		balance.text = "Open an island to edit resources." if not stock else "Try another search."
		amount.text = ""
	target.disabled = not item or not available.has(selected)
	target.text = "No eligible tiles" if target.disabled else "Set as harvest target"


func _quantity() -> float:
	var value := amount.text.strip_edges().replace(",", ".")
	if value.is_valid_float() and value.findn("e") == -1:
		var number := value.to_float()
		if number >= 0 and number <= ui.model.tools.MAX_STOCK:
			return number
	ui.message("Enter 0 to 999999999 without thousands separators.", true)
	return -1.0


func _increase(step: int) -> void:
	var value := _quantity()
	if value >= 0:
		amount.text = str(minf(value + step, ui.model.tools.MAX_STOCK))


func submit() -> void:
	if not amount.editable:
		return
	var value := _quantity()
	if value < 0:
		return
	if not ui.model.tools.set_stock(selected, value):
		ui.message("Could not update this resource.", true)
		return
	inspect_item()
	ui.message("Updated %s." % title.text)


func _choose_target() -> void:
	ui.changed.emit("target", selected)
	ui.select_tab("Automation")
