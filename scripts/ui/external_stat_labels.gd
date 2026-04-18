extends RefCounted

const EXTERNAL_STAT_ORDER := [
	"spirit_power",
	"divine_sense",
	"tenacity",
]

const EXTERNAL_STAT_LABELS := {
	"spirit_power": "修为",
	"divine_sense": "神石",
	"tenacity": "肉体强度",
}


static func get_label(stat_key: String) -> String:
	return str(EXTERNAL_STAT_LABELS.get(stat_key, stat_key))


static func build_rows(stats: Dictionary) -> Array:
	var rows: Array = []
	for stat_key in EXTERNAL_STAT_ORDER:
		rows.append({
			"key": stat_key,
			"label": get_label(stat_key),
			"value": int(stats.get(stat_key, 0)),
		})
	return rows


static func build_summary(stats: Dictionary) -> String:
	var segments: Array[String] = []
	for stat_key in EXTERNAL_STAT_ORDER:
		segments.append("%s %s" % [get_label(stat_key), int(stats.get(stat_key, 0))])
	return " | ".join(segments)


static func format_modifier(stat_key: String, value: int) -> String:
	if value == 0:
		return ""
	return "%s %+d" % [get_label(stat_key), value]
