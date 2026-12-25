extends RefCounted

var ui
var entries: ItemList
var choose: Button
var confirm: Button
var back: Button
var explanation: Label
var pending := ""


func build(menu: Control, page: Control) -> void:
	ui = menu
	ui._row(page, "backup")
	ui.backup_status = ui._label("", 14, ui.DIM)
	page.add_child(ui.backup_status)
	ui._section(page, "IMPORT OR RESTORE A SAVE")
	entries = ui._list(133)
	entries.item_selected.connect(_select)
	page.add_child(entries)
	explanation = ui._label("", 14, ui.DIM)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size.y = 38
	page.add_child(explanation)
	var row: HBoxContainer = ui._row_box(page)
	choose = ui._button("Select a save")
	choose.custom_minimum_size.x = 210
	choose.pressed.connect(_review)
	row.add_child(choose)
	back = ui._button("Cancel")
	back.pressed.connect(cancel)
	row.add_child(back)
	confirm = ui._button("Confirm and quit")
	confirm.custom_minimum_size.x = 210
	confirm.add_theme_color_override("font_color", ui.GOLD)
	confirm.pressed.connect(_confirm)
	row.add_child(confirm)


func populate() -> void:
	entries.clear()
	var offset: int = Time.get_time_zone_from_system().bias * 60
	for entry in ui.model.backups.sources():
		var date := Time.get_datetime_string_from_unix_time(entry.date + offset, true)
		var i := entries.add_item("%s     ·     %s" % [date, entry.title])
		entries.set_item_metadata(i, entry.path)
	entries.deselect_all()
	_select(-1)


func _select(index: int) -> void:
	pending = ""
	back.hide()
	confirm.hide()
	choose.show()
	choose.disabled = index < 0
	choose.text = "Select a save"
	explanation.text = "Choose a Steam save to copy or a local backup to restore. Your Steam save stays unchanged."
	if entries.item_count == 0:
		explanation.text = "No Steam saves or local backups found."
	elif index >= 0:
		var path: String = entries.get_item_metadata(index)
		choose.text = "Restore backup…" if path.begins_with("user://") else "Import Steam save…"


func _review() -> void:
	var selection := entries.get_selected_items()
	if selection.is_empty():
		return
	pending = entries.get_item_metadata(selection[0])
	explanation.text = "The game will close. Press Play again to back up your local save and replace it with this copy. Your Steam save stays unchanged."
	choose.hide()
	back.show()
	confirm.show()
	back.grab_focus()


func _confirm() -> void:
	if not pending.is_empty():
		ui.model.replace_save(pending)


func cancel() -> bool:
	if pending.is_empty():
		return false
	var selection := entries.get_selected_items()
	_select(selection[0] if not selection.is_empty() else -1)
	return true
