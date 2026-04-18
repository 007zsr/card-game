extends RefCounted

const WIDE_BREAKPOINT := 1500.0
const MEDIUM_BREAKPOINT := 1220.0
const COMPACT_BREAKPOINT := 960.0


static func clamp_int(value: float, min_value: int, max_value: int) -> int:
	return int(clamp(round(value), min_value, max_value))


static func shell_metrics(view_size: Vector2) -> Dictionary:
	return {
		"outer_margin_x": clamp_int(view_size.x * 0.04, 24, 72),
		"outer_margin_y": clamp_int(view_size.y * 0.035, 20, 56),
		"section_gap": clamp_int(view_size.y * 0.02, 16, 28),
		"content_padding": clamp_int(view_size.x * 0.012, 14, 26),
		"header_padding": clamp_int(view_size.x * 0.016, 20, 34),
		"header_min_height": clamp_int(view_size.y * 0.135, 104, 156),
		"title_size": clamp_int(view_size.x * 0.018, 26, 40),
		"subtitle_size": clamp_int(view_size.x * 0.009, 15, 21),
		"nav_gap": clamp_int(view_size.x * 0.008, 10, 18),
		"nav_button_height": clamp_int(view_size.y * 0.068, 48, 68),
		"nav_bar_height": clamp_int(view_size.y * 0.11, 84, 116),
	}


static func page_padding(view_size: Vector2) -> int:
	return clamp_int(view_size.x * 0.0105, 12, 24)


static func choose_columns(
	container_width: float,
	min_item_width: float,
	min_columns: int = 1,
	max_columns: int = 6
) -> int:
	if container_width <= 0.0:
		return min_columns
	return clampi(int(floor((container_width + 12.0) / min_item_width)), min_columns, max_columns)


static func choose_split_offset(
	total_width: float,
	preferred: float,
	min_value: float,
	max_ratio: float = 0.42
) -> int:
	if total_width <= 0.0:
		return int(preferred)
	var max_value: float = max(min_value, total_width * max_ratio)
	return clamp_int(preferred, int(min_value), int(max_value))


static func fit_rect(available_size: Vector2, content_size: Vector2, padding: float = 0.0) -> Dictionary:
	var usable_size := Vector2(
		max(available_size.x - padding * 2.0, 1.0),
		max(available_size.y - padding * 2.0, 1.0)
	)
	if content_size.x <= 0.0 or content_size.y <= 0.0:
		return {
			"scale": 1.0,
			"offset": Vector2.ZERO,
			"draw_size": content_size,
		}

	var scale_factor: float = min(usable_size.x / content_size.x, usable_size.y / content_size.y)
	var draw_size: Vector2 = content_size * scale_factor
	return {
		"scale": scale_factor,
		"offset": Vector2(
			(available_size.x - draw_size.x) * 0.5,
			(available_size.y - draw_size.y) * 0.5
		),
		"draw_size": draw_size,
	}
