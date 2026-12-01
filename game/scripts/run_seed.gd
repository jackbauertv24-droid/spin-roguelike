extends RefCounted

const MAX_SEED := 4294967295
const INVALID_SEED := -1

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
