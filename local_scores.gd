extends "res://globals/leaderboards_manager/leaderboards_manager.gd"


# The game can request a score upload even when Steam is offline.
func upload_score(_leaderboard_name: String, _score: int, _details: Dictionary = {}) -> void:
	pass


func load_leaderboard_entries(leaderboard_name: String) -> void:
	var empty: Array[LeaderboardEntry] = []
	leaderboard_scores_downloaded.emit(leaderboard_name, empty)
