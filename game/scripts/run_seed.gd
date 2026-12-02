extends RefCounted

const T := preload("res://scripts/tuning.gd")
const MAX_SEED := 4294967295
const INVALID_SEED := -1
const NO_CORE := -1
const META_KEY := "deadspin_meta_v1"
const META_FILE := "user://meta_v1.json"

static func parse_query(query: String) -> int:
	var seed := INVALID_SEED
	for field in query.trim_prefix("?").split("&", false):
		var pair := field.split("=", true, 1)
		var key := pair[0].replace("%73", "s").replace("%65", "e").replace("%64", "d")
		if key != "seed":
			continue
		if seed != INVALID_SEED or pair.size() != 2:
			return INVALID_SEED
		seed = parse_digits(pair[1])
		if seed == INVALID_SEED:
			return INVALID_SEED
	return seed

static func parse_digits(value: String) -> int:
	if value.is_empty():
		return INVALID_SEED
	var seed := 0
	var index := 0
	while index < value.length():
		# A URI-encoded ASCII digit has the form %30 through %39.
		if value[index] == "%":
			if value.substr(index, 2) != "%3" or index + 2 >= value.length():
				return INVALID_SEED
			index += 2
		var digit := value.unicode_at(index) - 48
		if digit < 0 or digit > 9:
			return INVALID_SEED
		seed = seed * 10 + digit
		if seed > MAX_SEED:
			return INVALID_SEED
		index += 1
	return seed

static func utc_day(unix_seconds: int) -> String:
	return Time.get_date_string_from_unix_time(unix_seconds)

static func resolve(query: String, day: String) -> int:
	var override := parse_query(query)
	return day.replace("-", "").to_int() if override == INVALID_SEED else override

static func parse_core(query: String, fallback := NO_CORE) -> int:
	var found := NO_CORE
	var seen := false
	for field in query.trim_prefix("?").split("&", false):
		var pair := field.split("=", true, 1)
		if not matches_query_token(pair[0], "core"):
			continue
		if seen or pair.size() != 2:
			return fallback
		seen = true
		for core_id in T.CORE_SLUGS.size():
			if matches_query_token(pair[1], T.CORE_SLUGS[core_id]):
				found = core_id
				break
	return found if seen and found != NO_CORE else fallback

static func parse_qa(query: String) -> Dictionary:
	var values := {}
	for field in query.trim_prefix("?").split("&", false):
		var pair := field.split("=", true, 1)
		for key in ["qa_bowl", "qa_phase", "qa_god", "qa_fps", "qa_core", "qa_unlock", "qa_hints", "qa_tutorial"]:
			if matches_query_token(pair[0], key):
				# A duplicate or missing value disables just this parameter.
				values[key] = pair[1] if pair.size() == 2 and not values.has(key) else ""
				break
	var bowl := 0
	for number in range(1, 4):
		if matches_query_token(values.get("qa_bowl", ""), str(number)):
			bowl = number
			break
	var core := NO_CORE
	for core_id in T.CORE_SLUGS.size():
		if matches_query_token(values.get("qa_core", ""), T.CORE_SLUGS[core_id]):
			core = core_id
			break
	var hints := -1
	if matches_query_token(values.get("qa_hints", ""), "1"):
		hints = 1
	elif matches_query_token(values.get("qa_hints", ""), "0"):
		hints = 0
	var tutorial := -1
	if matches_query_token(values.get("qa_tutorial", ""), "1"):
		tutorial = 1
	elif matches_query_token(values.get("qa_tutorial", ""), "0"):
		tutorial = 0
	return {
		"tutorial": tutorial,
		"bowl": bowl,
		"boss": bowl > 0 and matches_query_token(values.get("qa_phase", ""), "boss"),
		"god": matches_query_token(values.get("qa_god", ""), "1"),
		"fps": matches_query_token(values.get("qa_fps", ""), "1"),
		"core": core,
		"unlock": matches_query_token(values.get("qa_unlock", ""), "1"),
		"hints": hints,
	}

static func default_meta() -> Dictionary:
	return {"version": 1, "unlocked": [0], "selected": 0, "hints_done": false, "hazards_seen": [],
		"tutorial_seen": false, "tutorial_done": false}

static func sanitize_meta(data: Variant) -> Dictionary:
	var base := default_meta()
	if typeof(data) != TYPE_DICTIONARY:
		return base
	var unlocked: Array[int] = [0]
	var raw_unlocked = data.get("unlocked", [])
	if typeof(raw_unlocked) == TYPE_ARRAY:
		for item in raw_unlocked:
			if typeof(item) == TYPE_INT or typeof(item) == TYPE_FLOAT:
				var id := int(item)
				if float(id) == float(item) and id >= 0 and id < T.CORE_SLUGS.size() and not unlocked.has(id):
					unlocked.append(id)
	unlocked.sort()
	var selected := 0
	var raw_selected = data.get("selected", 0)
	if typeof(raw_selected) == TYPE_INT or typeof(raw_selected) == TYPE_FLOAT:
		var candidate := int(raw_selected)
		if float(candidate) == float(raw_selected) and unlocked.has(candidate):
			selected = candidate
	var raw_hints = data.get("hints_done", false)
	var hints_done: bool = bool(raw_hints) if typeof(raw_hints) == TYPE_BOOL else false
	var hazards_seen: Array[int] = []
	var raw_seen = data.get("hazards_seen", [])
	if raw_seen is Array:
		for item in raw_seen:
			if (typeof(item) == TYPE_INT or typeof(item) == TYPE_FLOAT) and item >= 0 and item < T.HAZARD_HINTS.size():
				var kind := int(item)
				if float(kind) == float(item) and not hazards_seen.has(kind):
					hazards_seen.append(kind)
	return {"version": 1, "unlocked": unlocked, "selected": selected,
		"hints_done": hints_done, "hazards_seen": hazards_seen,
		"tutorial_seen": data.get("tutorial_seen", false) is bool and bool(data.get("tutorial_seen", false)),
		"tutorial_done": data.get("tutorial_done", false) is bool and bool(data.get("tutorial_done", false))}

static func parse_meta(raw: String) -> Dictionary:
	if raw.strip_edges().is_empty():
		return default_meta()
	var json := JSON.new()
	if json.parse(raw) != OK:
		return default_meta()
	return sanitize_meta(json.data)

static func serialize_meta(state: Dictionary) -> String:
	var clean := sanitize_meta(state)
	return JSON.stringify({
		"version": 1,
		"unlocked": clean.unlocked,
		"selected": clean.selected,
		"hints_done": clean.hints_done,
		"hazards_seen": clean.hazards_seen,
		"tutorial_seen": clean.tutorial_seen,
		"tutorial_done": clean.tutorial_done,
	})

static func evaluate_unlocks(state: Dictionary, peak_rpm: float, kills: int,
		bosses_slain: int, parries: int, active_alloys: int) -> Array[int]:
	var unlocked: Array = state.get("unlocked", [0])
	var newly_unlocked: Array[int] = []
	var checks := {
		T.Core.GLASS: peak_rpm >= T.GLASS_UNLOCK_PEAK or kills >= T.GLASS_UNLOCK_KILLS,
		T.Core.BASTION: bosses_slain >= T.BASTION_UNLOCK_BOSSES or parries >= T.BASTION_UNLOCK_PARRIES,
		T.Core.SURGE: bosses_slain >= T.SURGE_UNLOCK_BOSSES or active_alloys >= T.SURGE_UNLOCK_ALLOYS,
	}
	for core_id in [T.Core.GLASS, T.Core.BASTION, T.Core.SURGE]:
		if checks[core_id] and not unlocked.has(core_id):
			unlocked.append(core_id)
			newly_unlocked.append(core_id)
	unlocked.sort()
	state["unlocked"] = unlocked
	return newly_unlocked

static func matches_query_token(encoded: String, token: String) -> bool:
	var cursor := 0
	for index in token.length():
		if cursor >= encoded.length():
			return false
		if encoded[cursor] == "%":
			if encoded.substr(cursor + 1, 2).to_lower() != "%02x" % token.unicode_at(index):
				return false
			cursor += 3
		elif encoded[cursor] == token[index]:
			cursor += 1
		else:
			return false
	return cursor == encoded.length()
