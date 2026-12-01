extends Control

const FIRE := Color("#edac65")
const CLOAK := Color("#e18978")
const PAPER := Color("#f3e9ca")
var current := Vector2.ZERO
var capacity := Vector2.ONE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(184, 63)

func set_health(core: float, keeper: float, core_limit: float, keeper_limit: float) -> void:
	var health := Vector2(ceilf(maxf(0, core)), ceilf(maxf(0, keeper)))
	var limits := Vector2(core_limit, keeper_limit)
	if current != health or capacity != limits:
		current = health
		capacity = limits
		queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	# A brazier and hood have different silhouettes even without their colors.
	draw_colored_polygon(PackedVector2Array([Vector2(4, 15), Vector2(7, 7), Vector2(9, 10), Vector2(14, 2),
		Vector2(15, 8), Vector2(19, 12), Vector2(17, 17), Vector2(7, 17)]), FIRE)
	draw_colored_polygon(PackedVector2Array([Vector2(9, 16), Vector2(13, 10), Vector2(15, 16)]), Color("#ffe2a1"))
	draw_polyline(PackedVector2Array([Vector2(4, 19), Vector2(7, 22), Vector2(16, 22), Vector2(19, 19)]), FIRE, 1.6, true)
	draw_colored_polygon(PackedVector2Array([Vector2(4, 54), Vector2(6, 44), Vector2(14, 37), Vector2(19, 46),
		Vector2(18, 54), Vector2(13, 52), Vector2(9, 56)]), CLOAK)
	draw_colored_polygon(PackedVector2Array([Vector2(8, 47), Vector2(12, 43), Vector2(16, 47), Vector2(12, 51)]), Color("#493e3a"))
	draw_health_row(font, 0, "烬火核心", current.x, capacity.x, FIRE)
	draw_health_row(font, 35, "守灯人", current.y, capacity.y, CLOAK)

func draw_health_row(font: Font, y: float, caption: String, health: float, limit: float, tint: Color) -> void:
	var left := 31.0
	var width := size.x - left - 3
	draw_string(font, Vector2(left, y + 15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPER)
	draw_string(font, Vector2(left, y + 15), str(int(health)), HORIZONTAL_ALIGNMENT_RIGHT, width, 15, PAPER)
	var track := Rect2(left, y + 21, width, 5)
	draw_rect(track, Color("#414740"))
	var fill := Rect2(track.position, Vector2(width * clampf(health / maxf(1, limit), 0, 1), track.size.y))
	draw_rect(fill, tint)
	for n in range(1, 4):
		var x := left + roundf(width * n / 4.0)
		draw_line(Vector2(x, y + 21), Vector2(x, y + 26), Color("#212723"), 1)
