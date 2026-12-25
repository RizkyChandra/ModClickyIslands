extends "res://globals/godot_steam/godot_steam.gd"


# Keep this profile local, including its achievements and save identity.
func initialize_steam() -> void:
	steam_initialized = false
