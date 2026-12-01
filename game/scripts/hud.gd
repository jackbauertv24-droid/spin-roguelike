extends Control

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Art := preload("res://scripts/art.gd")

const CYAN := Color("#2ce8f5")
const GOLD := Color("#ffe082")
const RED := Color("#ff625e")
const TRACK := Color("#424451")
const WEAPON_NAMES := ["BONE SCYTHE", "MAGMA CLEAVER", "TESLA COIL"]
const WEAPON_STATS := ["+120 RPM on kill", "1.85× damage", "Zaps and slows"]
const NO_TARGET := -1
const RESTART := -2

var wave_label: Label
var timer_label: Label
var score_label: Label
var speed_label: Label
var overdrive_label: Label
var launch_label: Label
var parry_label: Label
var draft: Control
var end_screen: Control
var end_title: Label
var end_stats: Label
var end_icons: Control
var restart: Button
var rpm_fraction := 0.0
var launch_fraction := 1.0
var parry_fraction := 1.0
var rpm_color := CYAN
var parry_flash := 0.0
var urgent_clock := 0.0
var pill_track := style(TRACK, Color.TRANSPARENT, 5, 0)
var pill_ready := style(CYAN, Color.TRANSPARENT, 5, 0)
var pill_dimmed := style(CYAN.darkened(0.55), Color.TRANSPARENT, 5, 0)

func configure(stamp: String, art: Art) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	wave_label = label(self, "", T.WAVE_LABEL, 27)
	timer_label = label(self, "", T.TIMER_LABEL, T.TIMER_FONT, HORIZONTAL_ALIGNMENT_CENTER)
	score_label = label(self, "", T.SCORE_LABEL, 24, HORIZONTAL_ALIGNMENT_RIGHT)
	speed_label = label(self, "", T.RPM_LABEL, 34, HORIZONTAL_ALIGNMENT_CENTER)
	label(self, "RPM", T.RPM_UNIT_LABEL, 20, HORIZONTAL_ALIGNMENT_CENTER)
	overdrive_label = label(self, "OVERDRIVE!", T.OVERDRIVE_LABEL, 30, HORIZONTAL_ALIGNMENT_CENTER)
	overdrive_label.modulate = GOLD
	launch_label = label(self, "LAUNCH", T.LAUNCH_LABEL, 24, HORIZONTAL_ALIGNMENT_CENTER)
	parry_label = label(self, "PARRY", T.PARRY_LABEL, 24, HORIZONTAL_ALIGNMENT_CENTER)
	var version := label(self, stamp, Rect2(T.STAMP_POSITION - Vector2(T.STAMP_SIZE.x, 0), T.STAMP_SIZE),
		T.STAMP_FONT, HORIZONTAL_ALIGNMENT_RIGHT)
	version.modulate.a = T.STAMP_ALPHA

	draft = overlay()
	label(draft, "BOLT A RIM WEAPON", T.DRAFT_TITLE, 42, HORIZONTAL_ALIGNMENT_CENTER)
	for slot in WEAPON_NAMES.size():
		var frame := card_rect(slot)
		var card := button(draft, "", frame)
		art.sprite(card, Art.WEAPONS[slot], 0, T.DRAFT_ICON_CENTER, T.DRAFT_ICON_SIZE)
		label(card, WEAPON_NAMES[slot], T.DRAFT_NAME, 22, HORIZONTAL_ALIGNMENT_CENTER)
		label(card, WEAPON_STATS[slot], T.DRAFT_STAT, 18, HORIZONTAL_ALIGNMENT_CENTER)

	end_screen = overlay()
	end_title = label(end_screen, "", T.END_TITLE, 58, HORIZONTAL_ALIGNMENT_CENTER)
	end_stats = label(end_screen, "", T.END_STATS, 31, HORIZONTAL_ALIGNMENT_CENTER)
	end_icons = Control.new()
	end_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_screen.add_child(end_icons)
	restart = button(end_screen, "SPIN AGAIN", restart_rect())

func reset() -> void:
	urgent_clock = 0.0
	parry_flash = 0.0
	draft.hide()
	end_screen.hide()
	for icon in end_icons.get_children():
		end_icons.remove_child(icon)
		icon.queue_free()

func sync(sim: Sim, dt: float, guard: float, art: Art) -> void:
	var remaining := maxi(0, T.WAVE_COUNT * T.WAVE_TIME - int(sim.ticks / float(T.HZ)))
	wave_label.text = "WAVE %d/%d" % [sim.wave + 1, T.WAVE_COUNT]
	timer_label.text = clock_text(remaining)
	timer_label.modulate = Color.WHITE
	if remaining < T.URGENT_TIME:
		urgent_clock += dt
		timer_label.modulate = Color.WHITE.lerp(RED, 0.65 + sin(urgent_clock * TAU) * 0.35)
	score_label.text = "KILLS  %d\nPEAK  %d" % [sim.kills, roundi(sim.peak)]
	speed_label.text = str(roundi(sim.rpm))
	overdrive_label.visible = sim.rpm >= T.OVERDRIVE_RPM
	rpm_color = GOLD if overdrive_label.visible else (RED if sim.rpm < T.DANGER_RPM else CYAN)
	speed_label.modulate = rpm_color
	rpm_fraction = sim.rpm / T.MAX_RPM
	launch_fraction = 1.0 - sim.launch_cd / T.LAUNCH_COOLDOWN
	parry_fraction = 1.0 - sim.parry_cd / T.PARRY_COOLDOWN
	var dim := parry_flash > 0.0
	parry_flash = maxf(0.0, parry_flash - dt)
	parry_label.modulate.a = T.AIM_DIM if dim else 1.0
	draft.visible = sim.phase == T.Phase.DRAFT
	if sim.phase == T.Phase.END and not end_screen.visible:
		end_screen.show()
		end_title.text = "BOWL CLEARED!" if sim.won else "TOPPLED!"
		end_title.modulate = GOLD if sim.won else RED
		end_stats.text = "TIME  %s\nPEAK RPM  %d\nKILLS  %d\nPARRIES  %d" % [
			clock_text(T.WAVE_COUNT * T.WAVE_TIME - remaining), roundi(sim.peak), sim.kills, sim.parries]
		for index in sim.weapons.size():
			var x := T.VIEW.x / 2.0 + (index - (sim.weapons.size() - 1) / 2.0) * T.END_ICON_GAP
			art.sprite(end_icons, Art.WEAPONS[sim.weapons[index]], 0, Vector2(x, T.END_ICON_Y), T.END_ICON_SIZE)
	restart.disabled = guard > 0.0
	queue_redraw()

func parry_feedback(result: StringName, _point: Vector2) -> void:
	if result == &"cooldown":
		parry_flash = T.PARRY_DIM_TIME

func _draw() -> void:
	var end := T.GAUGE_START + T.GAUGE_SWEEP
	draw_arc(T.GAUGE_CENTER, T.GAUGE_RADIUS, T.GAUGE_START, end, T.GAUGE_POINTS, TRACK, T.GAUGE_STROKE, true)
	if rpm_fraction > 0.0:
		draw_arc(T.GAUGE_CENTER, T.GAUGE_RADIUS, T.GAUGE_START,
			T.GAUGE_START + T.GAUGE_SWEEP * rpm_fraction, T.GAUGE_POINTS, rpm_color, T.GAUGE_STROKE, true)
	draw_pill(T.LAUNCH_PILL, launch_fraction, pill_ready)
	draw_pill(T.PARRY_PILL, parry_fraction, pill_dimmed if parry_flash > 0.0 else pill_ready)

func draw_pill(point: Vector2, fraction: float, fill: StyleBoxFlat) -> void:
	var bounds := Rect2(point, T.PILL_SIZE)
	draw_style_box(pill_track, bounds)
	if fraction > 0.0:
		bounds.size.x *= fraction
		draw_style_box(fill, bounds)

func target_at(point: Vector2, phase: int, guard: float) -> int:
	if phase == T.Phase.DRAFT:
		for slot in WEAPON_NAMES.size():
			if card_rect(slot).has_point(point):
				return slot
	if phase == T.Phase.END and guard <= 0.0 and restart_rect().has_point(point):
		return RESTART
	return NO_TARGET

static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [int(seconds / 60.0), seconds % 60]

static func card_rect(slot: int) -> Rect2:
	var horizontal := slot * (T.DRAFT_CARD_SIZE.x + T.DRAFT_CARD_GAP)
	return Rect2(T.DRAFT_CARD_ORIGIN + Vector2(horizontal, 0), T.DRAFT_CARD_SIZE)

static func restart_rect() -> Rect2:
	return Rect2(T.RESTART_CENTER - T.RESTART_SIZE / 2.0, T.RESTART_SIZE)

func overlay() -> Control:
	var panel := ColorRect.new()
	panel.color = Color(0.0, 0.0, 0.0, T.MODAL_ALPHA)
	panel.size = T.VIEW
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.hide()
	return panel

static func label(parent: Node, value: String, bounds: Rect2, font_size: int,
		alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.text = value
	item.position = bounds.position
	item.size = bounds.size
	item.horizontal_alignment = alignment
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_outline_color", Color("#100c15"))
	item.add_theme_constant_override("outline_size", 6)
	parent.add_child(item)
	return item

static func button(parent: Node, value: String, bounds: Rect2) -> Button:
	var item := Button.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.focus_mode = Control.FOCUS_NONE
	item.text = value
	item.position = bounds.position
	item.size = bounds.size
	item.add_theme_stylebox_override("normal", style(Color("#23212f"), GOLD, 16, 2))
	item.add_theme_stylebox_override("disabled", style(Color("#23212f"), TRACK, 16, 2))
	item.add_theme_font_size_override("font_size", 30)
	parent.add_child(item)
	return item

static func style(fill: Color, edge: Color, radius: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(radius)
	box.set_border_width_all(width)
	return box
