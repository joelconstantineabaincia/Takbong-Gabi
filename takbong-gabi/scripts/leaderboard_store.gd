extends RefCounted

const SAVE_PATH: String = "user://leaderboard.json"
const LEGACY_SAVE_PATH: String = "user://save_data.cfg"
const DEFAULT_PLAYER_NAME: String = "PLAYER"
const PLAYER_NAME_LIMIT: int = 12


static func normalize_name(player_name: String) -> String:
	return player_name.strip_edges().to_upper().substr(0, PLAYER_NAME_LIMIT)


static func get_last_player_name() -> String:
	return str(load_data().get("last_player_name", ""))


static func get_personal_best(player_name: String) -> int:
	return personal_best_from_data(load_data(), player_name)


static func personal_best_from_data(data: Dictionary, player_name: String) -> int:
	var scores: Variant = data.get("scores", {})
	if not (scores is Dictionary):
		return 0
	var normalized_name := normalize_name(player_name)
	return maxi(int(scores.get(normalized_name, 0)), 0)


static func get_top_scores(limit: int = 5) -> Array[Dictionary]:
	return top_scores_from_data(load_data(), limit)


static func top_scores_from_data(data: Dictionary, limit: int = 5) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var scores: Variant = data.get("scores", {})
	if not (scores is Dictionary):
		return records

	for player_name in scores:
		records.append({
			"name": str(player_name),
			"score": maxi(int(scores[player_name]), 0),
		})

	records.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			var left_score: int = int(left["score"])
			var right_score: int = int(right["score"])
			if left_score == right_score:
				return str(left["name"]) < str(right["name"])
			return left_score > right_score
	)

	var top_records: Array[Dictionary] = []
	var record_count: int = mini(maxi(limit, 0), records.size())
	for index in range(record_count):
		top_records.append(records[index])
	return top_records


static func save_last_player_name(player_name: String) -> String:
	var normalized_name := normalize_name(player_name)
	if normalized_name.is_empty():
		normalized_name = DEFAULT_PLAYER_NAME

	var data := load_data()
	data["last_player_name"] = normalized_name
	_write_data(data)
	return normalized_name


static func record_run(player_name: String, distance: int) -> Dictionary:
	var normalized_name := normalize_name(player_name)
	if normalized_name.is_empty():
		normalized_name = DEFAULT_PLAYER_NAME

	var data := load_data()
	var scores: Dictionary = data["scores"]
	var previous_best: int = int(scores.get(normalized_name, 0))
	var run_distance: int = maxi(distance, 0)
	var best_score: int = maxi(previous_best, run_distance)
	scores[normalized_name] = best_score
	data["scores"] = scores
	data["last_player_name"] = normalized_name
	_write_data(data)

	return {
		"player_name": normalized_name,
		"previous_best": previous_best,
		"best_score": best_score,
		"is_new_best": run_distance > previous_best,
	}


static func load_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return _load_legacy_data()

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open leaderboard file: %s" % error_string(FileAccess.get_open_error()))
		return _empty_data()

	var parser := JSON.new()
	var parse_error: Error = parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		push_error(
			"Could not parse leaderboard file at line %d: %s"
			% [parser.get_error_line(), parser.get_error_message()]
		)
		return _empty_data()
	if not (parser.data is Dictionary):
		push_error("Leaderboard file must contain a JSON object.")
		return _empty_data()

	var stored_data: Dictionary = parser.data
	var stored_scores: Variant = stored_data.get("scores", {})
	if not (stored_scores is Dictionary):
		push_error("Leaderboard scores must be a JSON object.")
		return _empty_data()

	var scores: Dictionary = {}
	for raw_name in stored_scores:
		var normalized_name := normalize_name(str(raw_name))
		var raw_score: Variant = stored_scores[raw_name]
		if normalized_name.is_empty() or not (raw_score is int or raw_score is float):
			push_warning("Ignoring an invalid leaderboard entry.")
			continue
		var score: int = maxi(int(raw_score), 0)
		scores[normalized_name] = maxi(int(scores.get(normalized_name, 0)), score)

	return {
		"last_player_name": normalize_name(str(stored_data.get("last_player_name", ""))),
		"scores": scores,
	}


static func _load_legacy_data() -> Dictionary:
	var data := _empty_data()
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return data

	var config := ConfigFile.new()
	var load_error: Error = config.load(LEGACY_SAVE_PATH)
	if load_error != OK:
		push_warning("Could not migrate the previous high score: %s" % error_string(load_error))
		return data

	var old_high_score: int = maxi(int(config.get_value("stats", "high_score", 0)), 0)
	if old_high_score > 0:
		data["last_player_name"] = DEFAULT_PLAYER_NAME
		var scores: Dictionary = data["scores"]
		scores[DEFAULT_PLAYER_NAME] = old_high_score
		data["scores"] = scores
	return data


static func _write_data(data: Dictionary) -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open leaderboard file for writing: %s" % error_string(FileAccess.get_open_error()))
		return false

	file.store_string(JSON.stringify(data, "\t"))
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		push_error("Could not write leaderboard file: %s" % error_string(write_error))
		return false
	return true


static func _empty_data() -> Dictionary:
	return {
		"last_player_name": "",
		"scores": {},
	}
