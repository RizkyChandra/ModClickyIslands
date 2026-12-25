extends Control

signal changed(key: String, value: Variant)
signal closed
signal reset_requested

const GOLD := Color("f2bf65")
const INK := Color("1c1821")
const TEXT := Color("f8efde")
const DIM := Color("c0b7c7")
const LINE := Color("463d4d")
const MUTED := Color("27232e")
const TABS := ["Gameplay", "Automation", "Resources", "Visual", "Saves"]
const LABELS := {
	"auto": "Auto-click", "rate": "Clicks per second", "speed": "Game speed",
	"click": "Click multiplier", "production": "Production multiplier",
	"crt": "CRT effect", "backup": "Automatic backups", "free_build": "Free building",
	"infinite": "Infinite resources", "harvest": "Auto-harvest",
	"harvest_rate": "Harvests per second", "zoom": "Extended zoom", "shake": "Camera shake",
}

var model
var sheet := PanelContainer.new()
var column := VBoxContainer.new()
var page_box := Control.new()
var pages := {}
var tabs := {}
var current := "Gameplay"
var buttons := {}
var summary: Label
var status: Label
var target: Label
var backup_status: Label
var resource_editor
var save_picker


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	model = get_parent()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("090711a8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := _box(INK, Color("b7975e"), 6)
	frame.shadow_size = 12
	frame.shadow_color = Color("06040c99")
	frame.content_margin_left = 24
	frame.content_margin_right = 24
	frame.content_margin_top = 20
	frame.content_margin_bottom = 20
	sheet.add_theme_stylebox_override("panel", frame)
	sheet.custom_minimum_size.x = 710
	add_child(sheet)
	sheet.add_child(column)
	column.add_theme_constant_override("separation", 13)
	_header()
	var navigation := _row_box(column, 6)
	for title in TABS:
		var tab := _button(title)
		tab.custom_minimum_size = Vector2(127, 37)
		tab.toggle_mode = true
		tab.pressed.connect(select_tab.bind(title))
		navigation.add_child(tab)
		tabs[title] = tab
	page_box.custom_minimum_size = Vector2(662, 356)
	column.add_child(page_box)
	for title in TABS:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 11)
		page_box.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pages[title] = page
		page.hide()
	_gameplay(pages.Gameplay)
	_automation(pages.Automation)
	_visual(pages.Visual)
	var folder: String = get_script().resource_path.get_base_dir()
	resource_editor = load(folder.path_join("resource_editor.gd")).new()
	resource_editor.build(self, pages.Resources)
	save_picker = load(folder.path_join("save_picker.gd")).new()
	save_picker.build(self, pages.Saves)
	_rule(column)
	var footer := _row_box(column)
	var reset := _button("Reset settings")
	reset.custom_minimum_size.x = 130
	reset.pressed.connect(_reset)
	footer.add_child(reset)
	status = _label("", 13, DIM)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(status)
	resized.connect(_place)
	sheet.resized.connect(_place)
	_place.call_deferred()


func _header() -> void:
	var header := _row_box(column, 12)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(46, 42)
	icon.draw.connect(_draw_island.bind(icon))
	header.add_child(icon)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(_label("Clicky Islands", 24, TEXT))
	titles.add_child(_label("Mod menu   /   v2.0.0   /   Local profile", 13, DIM))
	var close := _button("Close   F1")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	header.add_child(close)


func _gameplay(page: VBoxContainer) -> void:
	_section(page, "SPEED & PRODUCTION")
	for key in ["speed", "click", "production"]:
		_row(page, key)
	summary = _label("", 14, GOLD)
	page.add_child(summary)
	_section(page, "BUILDING & RESOURCES")
	_row(page, "free_build")
	_row(page, "infinite")
	page.add_child(_label("Spent resources return to your stock. Add missing items in Resources.", 14, DIM))


func _automation(page: VBoxContainer) -> void:
	_section(page, "UNDER THE CURSOR")
	_row(page, "auto")
	_row(page, "rate")
	_section(page, "ISLAND HARVESTING")
	_row(page, "harvest")
	_row(page, "harvest_rate")
	var row := _row_box(page)
	target = _label("", 15, GOLD)
	target.clip_text = true
	target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(target)
	var all := _button("All")
	all.pressed.connect(func(): changed.emit("target", 0))
	row.add_child(all)
	var pick := _button("Choose resource")
	pick.custom_minimum_size.x = 165
	pick.pressed.connect(select_tab.bind("Resources"))
	row.add_child(pick)
	page.add_child(_label("Auto-harvest cycles through revealed tiles that require no materials.", 14, DIM))


func _visual(page: VBoxContainer) -> void:
	_section(page, "CAMERA")
	_row(page, "zoom")
	_row(page, "shake")
	page.add_child(_label("Scroll to zoom from 1× to 16×. Middle-click to return to 4×.", 14, DIM))
	_section(page, "DISPLAY")
	_row(page, "crt")
	page.add_child(_label("Turn off the CRT effect to remove scanlines.", 14, DIM))
	_section(page, "STATS PANEL")
	page.add_child(_label("F8   Show or hide      Shift + F8   Move      Ctrl + F8   Reset", 14, TEXT))


func opened() -> void:
	resource_editor.opened()
	select_tab(current)


func select_tab(title: String) -> void:
	current = title
	save_picker.cancel()
	for name in TABS:
		tabs[name].set_pressed_no_signal(name == title)
		pages[name].visible = name == title
	if title == "Saves":
		save_picker.populate()
	if title == "Resources":
		resource_editor.inspect_item()
	model._refresh()


func cancel_confirmation() -> bool:
	return save_picker.cancel()


func _reset() -> void:
	cancel_confirmation()
	reset_requested.emit()
	if current == "Saves":
		save_picker.populate()


func _place() -> void:
	var ratio := minf(1.0, minf((size.x - 18) / sheet.size.x, (size.y - 18) / sheet.size.y))
	sheet.scale = Vector2.ONE * maxf(0.1, ratio)
	sheet.position = ((size - sheet.size * sheet.scale) * 0.5).round()


func _row_box(parent: Control, gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _row(page: Control, key: String) -> void:
	var row := _row_box(page, 6)
	var label := _label(LABELS[key], 16, TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	buttons[key] = {}
	var choices: Array = model.CHOICES[key]
	for value in choices:
		var caption: String
		if key in ["crt", "shake"]:
			caption = "Off" if value else "On"
		elif value is bool:
			caption = "On" if value else "Off"
		elif key in ["rate", "harvest_rate"]:
			caption = str(value)
		else:
			caption = "0.5×" if value == 0.5 else "%d×" % value
		var choice := _button(caption)
		choice.custom_minimum_size.x = 104 if value is bool else 390.0 / choices.size() - 6.0
		choice.toggle_mode = true
		choice.pressed.connect(_select.bind(key, value))
		row.add_child(choice)
		buttons[key][value] = choice


func _select(key: String, value: Variant) -> void:
	changed.emit(key, value)
	if key == "backup" and value:
		save_picker.populate()
	buttons[key][value].set_pressed_no_signal(true)


func refresh(options: Dictionary, copies: int, warning: String) -> void:
	for key in buttons:
		for value in buttons[key]:
			buttons[key][value].set_pressed_no_signal(options[key] == value)
	summary.text = "Total yield    •    Clicks %d×    ·    Workers %d×" % [
		options.click * options.production, options.production]
	var chosen := "All resources"
	if options.target:
		chosen = resource_editor.item_name(GameResources.get_stock_item(options.target))
		if not resource_editor.available.has(options.target):
			chosen += " (unavailable)"
	target.text = "Target    •    " + chosen
	backup_status.text = "%d of %d local backups" % [copies, model.backups.LIMIT]
	if not options.backup:
		backup_status.text += "   ·   Existing backups are kept"
	message("Settings save automatically" if warning.is_empty() else warning, not warning.is_empty())


func message(value: String, problem := false) -> void:
	status.text = value
	status.add_theme_color_override("font_color", Color("ff9387") if problem else DIM)


func _list(height: int) -> ItemList:
	var list := ItemList.new()
	list.custom_minimum_size.y = height
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(24, 24)
	list.add_theme_color_override("font_color", TEXT)
	list.add_theme_color_override("font_selected_color", GOLD)
	list.add_theme_font_size_override("font_size", 15)
	list.add_theme_constant_override("v_separation", 9)
	list.add_theme_constant_override("h_separation", 12)
	var style := _box(Color("141119"), LINE)
	style.set_content_margin_all(9)
	list.add_theme_stylebox_override("panel", style)
	list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	list.add_theme_stylebox_override("selected", _box(Color("41342d"), Color("725335")))
	list.add_theme_stylebox_override("selected_focus", _box(Color("41342d"), Color("725335")))
	return list


func _edit(hint: String) -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = hint
	line.custom_minimum_size.y = 36
	line.add_theme_font_size_override("font_size", 15)
	line.add_theme_color_override("font_color", TEXT)
	var normal := _box(Color("141119"), LINE)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	line.add_theme_stylebox_override("normal", normal)
	line.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD))
	return line


func _section(parent: Control, title: String) -> void:
	var row := _row_box(parent, 12)
	var label := _label(title, 13, GOLD)
	label.custom_minimum_size.y = 25
	row.add_child(label)
	_rule(row)


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(line)


func _label(value: String, pixels: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	return label


func _button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(92, 34)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", DIM)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_stylebox_override("normal", _box(MUTED, LINE))
	button.add_theme_stylebox_override("hover", _box(Color("38303b"), Color("9e8763")))
	button.add_theme_stylebox_override("pressed", _box(GOLD, Color("ffda84")))
	button.add_theme_stylebox_override("hover_pressed", _box(Color("ffda84"), TEXT))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, Color("ffe7ae")))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func _box(fill: Color, border: Color, radius := 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.corner_detail = 1
	box.anti_aliasing = false
	return box


func _draw_island(icon: Control) -> void:
	var pixels := [
		"......g..ggg...", "....gggggg..g..", "...ggg.GGggg...", "..g..GGtG..gg..",
		"....GG.t.G..G..", "....G..t..G....", "......tt.......", "......tt.......",
		".....sttsss....", "...sssssssss...", "..sssyyyyyyyss.", ".wwwwwwwwwwwww.",
		"...WWWW..WWWW..", ".www...www.....",
	]
	var colors := {"g": "99d591", "G": "4a9a79", "t": "d48b4b", "s": "ffda82",
		"y": "daa353", "w": "76dbe3", "W": "3987a3"}
	for y in pixels.size():
		for x in pixels[y].length():
			var pixel: String = pixels[y][x]
			if colors.has(pixel):
				icon.draw_rect(Rect2(3 * x, 3 * y + 4, 3, 3), Color(colors[pixel]))
