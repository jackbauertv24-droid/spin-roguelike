extends Control

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Art := preload("res://scripts/art.gd")

const CYAN := Color("#2ce8f5")
const GOLD := Color("#ffe082")
const RED := Color("#ff625e")
const TRACK := Color("#424451")
const NO_TARGET := -1
const RESTART := -2
const REFORGE := -3
const SHARE_CARD := -4
const SAVE_CARD := -5
const COPY_LINK := -6
const SOCKET_TARGET := 10

var wave_label: Label
var qa_label: Label
var boss_label: Label
var boss_bar: ProgressBar
var draft_title: Label
var timer_label: Label
var score_label: Label
var speed_label: Label
var overdrive_label: Label
var launch_label: Label
var parry_label: Label
var draft: Control
var end_screen: Control
var cards: Array[Dictionary] = []
var draft_sockets: Array[Button] = []
var gyro: Label
var reforge_button: Button
var last_hand: Array[int] = []
var last_socket := -1
var last_reforge := false
var end_title: Label
var end_stats: Label
var end_icons: Control
var end_seed: Label
var share_status: Label
var share_card: Button
var save_card: Button
var copy_link: Button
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
	qa_label = label(self, "QA RUN", Rect2(28, 76, 168, 30), 22)
	qa_label.modulate = GOLD
	timer_label = label(self, "", T.TIMER_LABEL, T.TIMER_FONT, HORIZONTAL_ALIGNMENT_CENTER)
	score_label = label(self, "", T.SCORE_LABEL, 24, HORIZONTAL_ALIGNMENT_RIGHT)
	boss_label = label(self, "", Rect2(190, 20, 340, 28), 20, HORIZONTAL_ALIGNMENT_CENTER)
	boss_label.modulate = GOLD
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(200, 52)
	boss_bar.size = Vector2(320, 16)
	boss_bar.max_value = 1.0
	boss_bar.show_percentage = false
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_theme_stylebox_override("background", style(Color("#2b2230"), GOLD, 4, 1))
	boss_bar.add_theme_stylebox_override("fill", style(Color("#e0343e"), GOLD, 4, 1))
	add_child(boss_bar)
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
	draft_title = label(draft, "", T.DRAFT_TITLE, 34, HORIZONTAL_ALIGNMENT_CENTER)
	art.sprite(draft, Art.CORE, 0, T.BLUEPRINT_CENTER, T.CORE_SIZE)
	draft_sockets = make_slots(draft, T.BLUEPRINT_CENTER)
	gyro = label(draft, "", T.GYRO_LABEL, 23, HORIZONTAL_ALIGNMENT_CENTER)
	gyro.modulate = CYAN
	for slot in T.CARD_COUNT:
		var card := button(draft, "", card_rect(slot))
		var icon := art.sprite(card, Art.WEAPONS[0], 0, T.DRAFT_ICON_CENTER, T.DRAFT_ICON_SIZE)
		var badge := label(card, "", T.CARD_BADGE, 14, HORIZONTAL_ALIGNMENT_CENTER)
		badge.modulate = GOLD
		badge.add_theme_stylebox_override("normal", style(Color("#463349"), GOLD, 12, 1))
		cards.append({"icon": icon, "badge": badge,
			"name": label(card, "", T.DRAFT_NAME, 20, HORIZONTAL_ALIGNMENT_CENTER),
			"stat": label(card, "", T.DRAFT_STAT, 16, HORIZONTAL_ALIGNMENT_CENTER),
			"mass": label(card, "", T.CARD_MASS, 15, HORIZONTAL_ALIGNMENT_CENTER),
			"partner": label(card, "", T.CARD_PARTNER, 14, HORIZONTAL_ALIGNMENT_CENTER)})
	reforge_button = button(draft, "REFORGE (-300 RPM)", T.REFORGE_RECT)

	end_screen = overlay()
	end_title = label(end_screen, "", T.END_TITLE, 50, HORIZONTAL_ALIGNMENT_CENTER)
	end_stats = label(end_screen, "", T.END_STATS, 25, HORIZONTAL_ALIGNMENT_CENTER)
	end_icons = Control.new()
	end_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_screen.add_child(end_icons)
	end_seed = label(end_screen, "", T.END_SEED, 24, HORIZONTAL_ALIGNMENT_CENTER)
	share_status = label(end_screen, "", T.END_SHARE_STATUS, 24, HORIZONTAL_ALIGNMENT_CENTER)
	share_card = button(end_screen, "SHARE CARD", T.END_SHARE_CARD)
	save_card = button(end_screen, "SAVE PNG", T.END_SAVE_CARD)
	copy_link = button(end_screen, "COPY CHALLENGE LINK", T.END_COPY_LINK)
	for action in [share_card, save_card, copy_link]:
		action.add_theme_font_size_override("font_size", 22)
	share_card.visible = OS.has_feature("web")
	copy_link.visible = share_card.visible
	if not share_card.visible:
		save_card.position.x = (T.VIEW.x - save_card.size.x) * 0.5
	restart = button(end_screen, "SPIN AGAIN", restart_rect())

func reset() -> void:
	urgent_clock = 0.0
	parry_flash = 0.0
	draft.hide()
	last_hand.clear()
	end_screen.hide()
	share_status.text = ""
	set_card_ready(false)
	for icon in end_icons.get_children():
		end_icons.remove_child(icon)
		icon.queue_free()

func sync(sim: Sim, dt: float, guard: float, art: Art) -> void:
	var remaining := maxi(0, T.WAVE_TIME - int(sim.stage_ticks / float(T.HZ)))
	wave_label.text = "%s %d/%d" % ["BOSS" if sim.boss_active else "BOWL", sim.wave + 1, T.WAVE_COUNT]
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
	if sim.phase == T.Phase.DRAFT and (not draft.visible or last_hand != sim.draft_hand
			or last_socket != sim.target_socket or last_reforge != sim.draft_rerolled):
		update_draft(sim, art)
	draft.visible = sim.phase == T.Phase.DRAFT
	var show_top := not draft.visible and sim.phase != T.Phase.END
	wave_label.visible = show_top
	qa_label.visible = sim.qa_run and show_top
	timer_label.visible = show_top and not sim.boss_active
	score_label.visible = show_top
	boss_label.visible = show_top and sim.boss_active
	boss_bar.visible = boss_label.visible
	if boss_label.visible:
		var bosses := sim.live_bosses()
		var hp := 0.0
		var suffix := ""
		for boss in bosses:
			hp += boss.hp
			if boss.kind == T.Enemy.GOLIATH and not boss.ring_armed():
				suffix = "  [EXPOSED]"
			elif boss.unbound:
				suffix = "  [UNBOUND]"
		boss_label.text = T.BOSS_NAMES[sim.wave] + suffix
		boss_bar.value = hp / T.BOSS_HP[sim.wave]
	if sim.phase == T.Phase.END and not end_screen.visible:
		end_screen.show()
		end_title.text = result_title(sim)
		end_seed.text = "%sSEED  %d" % ["QA RUN  |  " if sim.qa_run else "", sim.run_seed]
		var web_result := OS.has_feature("web") and not sim.qa_run
		share_card.visible = web_result
		copy_link.visible = web_result
		save_card.visible = not sim.qa_run
		end_title.modulate = GOLD if sim.won else RED
		end_stats.text = "BOSSES  %d/3\nTIME  %s\nPEAK RPM  %d\nKILLS  %d\nPARRIES  %d" % [
			sim.bosses_slain, clock_text(int(sim.sim_time)), roundi(sim.peak), sim.kills, sim.parries]
		art.sprite(end_icons, Art.CORE, 0, T.END_BLUEPRINT_CENTER, T.CORE_SIZE)
		update_slots(make_slots(end_icons, T.END_BLUEPRINT_CENTER), sim, art, -1)
	restart.disabled = guard > 0.0
	queue_redraw()

func set_card_ready(ready: bool) -> void:
	share_card.disabled = not ready
	save_card.disabled = not ready

static func result_title(sim: Sim) -> String:
	return "GAUNTLET CLEARED!" if sim.won else "TOPPLED!"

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

func target_at(point: Vector2, sim: Sim, guard: float) -> int:
	if sim.phase == T.Phase.DRAFT:
		for index in T.CARD_COUNT:
			if card_rect(index).has_point(point):
				return index
		for slot in T.SOCKETS:
			if sim.weapons[slot] == Sim.NO_WEAPON:
				if point.distance_to(socket_center(T.BLUEPRINT_CENTER, slot)) <= T.BLUEPRINT_SLOT / 2.0:
					return SOCKET_TARGET + slot
		if sim.can_reforge() and T.REFORGE_RECT.has_point(point):
			return REFORGE
	if sim.phase == T.Phase.END and guard <= 0.0:
		if restart_rect().has_point(point):
			return RESTART
		if share_card.visible and not share_card.disabled and share_card.get_rect().has_point(point):
			return SHARE_CARD
		if save_card.visible and not save_card.disabled and save_card.get_rect().has_point(point):
			return SAVE_CARD
		if copy_link.visible and copy_link.get_rect().has_point(point):
			return COPY_LINK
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

func update_draft(sim: Sim, art: Art) -> void:
	draft_title.text = "BOSS SLAIN - FORGE & DESCEND" if sim.post_boss_draft else "BOLT A RIM WEAPON"
	last_hand = sim.draft_hand.duplicate()
	last_socket = sim.target_socket
	last_reforge = sim.draft_rerolled
	reforge_button.disabled = not sim.can_reforge()
	update_slots(draft_sockets, sim, art, sim.target_socket)
	gyro.text = "BALANCED GYRO (-15% DRAIN)" if sim.balanced_gyro else ""
	if sim.eccentricity > 0.0:
		gyro.text = "LOPSIDED WHIP (+%d%% DAMAGE)" % roundi(sim.eccentricity * T.WOBBLE_DAMAGE * 100)
	for index in T.CARD_COUNT:
		var kind := sim.draft_hand[index]
		var card := cards[index]
		var owned := sim.weapons.has(kind)
		var alloy := sim.preview_alloy(kind, sim.target_socket)
		var imbalance := sim.preview_imbalance(kind, sim.target_socket).length()
		var occupied := T.SOCKETS.size() - sim.weapons.count(Sim.NO_WEAPON) + int(not owned)
		card.icon.texture = art.texture(Art.WEAPONS[kind])
		card.icon.scale = T.DRAFT_ICON_SIZE / card.icon.texture.get_size() if card.icon.texture != null else Vector2.ONE
		card.name.text = T.WEAPON_NAMES[kind].to_upper()
		card.stat.text = T.WEAPON_STATS[kind]
		card.mass.text = "%.1f MASS" % Sim.socket_mass(kind, 2 if owned else 1)
		if imbalance <= T.GYRO_LIMIT + 1e-6 and occupied >= 2:
			card.mass.text += "  |  GYRO"
		elif imbalance > T.IMBALANCE_BASE:
			card.mass.text += "  |  WHIP"
		card.partner.text = "Alloy: + " + T.WEAPON_NAMES[Sim.partner(kind)]
		card.badge.text = ("* FUSE -> TIER II" if owned else
			("+ " + T.ALLOY_NAMES[alloy].to_upper() if alloy >= 0 else ""))
		card.badge.visible = not card.badge.text.is_empty()

static func socket_center(center: Vector2, slot: int) -> Vector2:
	return center + Sim.local_direction(slot) * T.BLUEPRINT_RADIUS

func make_slots(parent: Node, center: Vector2) -> Array[Button]:
	var slots: Array[Button] = []
	var dimensions := Vector2.ONE * T.BLUEPRINT_SLOT
	for index in T.SOCKETS:
		var item := button(parent, "", Rect2(socket_center(center, index) - dimensions / 2.0, dimensions))
		var icon := Sprite2D.new()
		icon.position = dimensions / 2.0
		item.add_child(icon)
		label(item, "", T.SLOT_TIER, 14, HORIZONTAL_ALIGNMENT_CENTER)
		slots.append(item)
	return slots

func update_slots(slots: Array[Button], sim: Sim, art: Art, selected: int) -> void:
	for index in T.SOCKETS:
		var item := slots[index]
		var kind := sim.weapons[index]
		var tier := sim.socket_tier[index]
		var icon: Sprite2D = item.get_child(0)
		var tier_label: Label = item.get_child(1)
		icon.texture = art.texture(Art.WEAPONS[kind]) if kind != Sim.NO_WEAPON else null
		icon.scale = Vector2.ONE * float(T.SOCKET_ICON_SCALE[maxi(0, tier - 1)])
		tier_label.text = "II" if tier == 2 else ""
		tier_label.modulate = GOLD
		var border := CYAN if index == selected else (GOLD if tier == 2 else TRACK)
		item.add_theme_stylebox_override("normal", style(Color("#23212f"), border, 32, 2))
