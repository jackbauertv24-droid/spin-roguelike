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
const SKIP_TUTORIAL := -7
const REPLAY_TUTORIAL := -8
const SOCKET_TARGET := 10
const CORE_TARGET := 20

var tutorial_can_skip := false
var tutorial_chrome_active := false
var tutorial_skip: Button
var tutorial_replay: Button
var tutorial_guide: Dictionary
var tutorial_build: Dictionary
var tutorial_draft_prompt: Label
var tutorial_tap: Label
var tutorial_note: Label
var tutorial_launch_frame: Panel
var tutorial_parry_frame: Panel
var training_outline := style(Color.TRANSPARENT, CYAN, 12, 2)
var training_gold_outline := style(Color.TRANSPARENT, GOLD, 12, 2)
var training_guide_style := style(Color("#181521d8"), CYAN, 12, 2)
var training_ready_style := style(Color("#181521d8"), GOLD, 12, 2)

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
var hazard_hint: Panel
var hazard_hint_label: Label
var hazard_hint_point := Vector2.ZERO
var hazard_hint_time := 0.0
var play_hint: Panel
var play_hint_icon: Sprite2D
var play_hint_label: Label
var draft_hint: Panel
var draft_hint_icon: Sprite2D
var draft_hint_label: Label
var draft: Control
var draft_core_icon: Sprite2D
var end_screen: Control
var end_cores: Control
var end_core_banner: Label
var end_core_cards: Array[Dictionary] = []
var end_core_info: Label
var cards: Array[Dictionary] = []
var draft_sockets: Array[Button] = []
var gyro: Label
var reforge_button: Button
var last_hand: Array[int] = []
var last_socket := -1
var last_reforge := false
var last_draft_core := -1
var end_title: Label
var end_stats: Label
var end_reason: Label
var goal_panel: Panel
var goal_label: Label
var spin_label: Label
var low_spin_label: Label
var gain_label: Label
var gain_origin := Vector2.ZERO
var gain_elapsed := 0.0
var credited_gain := 0.0
var play_visible := false
var guide_hint: Panel
var guide_hint_icon: Sprite2D
var guide_hint_label: Label
var end_icons: Control
var end_seed: Label
var share_status: Label
var share_card: Button
var save_card: Button
var copy_link: Button
var restart: Button
var fps_panel: Panel
var fps_label: Label
var show_fps := false
var fps_elapsed := 0.0
var fps_frames := 0
var rpm_fraction := 0.0
var launch_fraction := 1.0
var parry_fraction := 1.0
var rpm_color := CYAN
var parry_flash := 0.0
var parry_pulse := 0.0
var refund_flash := 0.0
var player_hit_flash := 0.0
var low_spin_clock := 0.0
var hints_done := false
var hints_suppressed := false
var active_play_hint := -1
var play_hint_fade := 0.0
var hint2_triggered := false
var hint2_dismissed := false
var hint2_elapsed := 0.0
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
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_label.modulate = Color("#c3bacb")
	goal_panel = Panel.new()
	goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_panel.position = T.GOAL_RECT.position
	goal_panel.size = T.GOAL_RECT.size
	goal_panel.add_theme_stylebox_override("panel", style(Color("#15111eeb"), Color.TRANSPARENT, 12, 0))
	add_child(goal_panel)
	goal_label = label(goal_panel, "", Rect2(Vector2.ZERO, T.GOAL_RECT.size), 36, HORIZONTAL_ALIGNMENT_CENTER)
	goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	speed_label.pivot_offset = T.RPM_LABEL.size * 0.5
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spin_label = label(self, "SPIN = LIFE", T.RPM_UNIT_LABEL, 24, HORIZONTAL_ALIGNMENT_CENTER)
	spin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	low_spin_label = label(self, "LOW SPIN", T.LOW_SPIN_RECT, 22)
	low_spin_label.modulate = RED
	overdrive_label = label(self, "OVERDRIVE!", T.OVERDRIVE_LABEL, 30, HORIZONTAL_ALIGNMENT_CENTER)
	overdrive_label.modulate = GOLD
	launch_label = label(self, "LAUNCH", T.LAUNCH_LABEL, 24, HORIZONTAL_ALIGNMENT_CENTER)
	parry_label = label(self, "PARRY", T.PARRY_LABEL, 24, HORIZONTAL_ALIGNMENT_CENTER)
	var version := label(self, stamp, Rect2(T.STAMP_POSITION - Vector2(T.STAMP_SIZE.x, 0), T.STAMP_SIZE),
		T.STAMP_FONT, HORIZONTAL_ALIGNMENT_RIGHT)
	version.modulate.a = T.STAMP_ALPHA

	hazard_hint = Panel.new()
	hazard_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hazard_hint.size = Vector2(384, 36)
	hazard_hint.add_theme_stylebox_override("panel", style(Color("#181521ed"), CYAN, 8, 1))
	add_child(hazard_hint)
	hazard_hint_label = label(hazard_hint, "", Rect2(Vector2.ZERO, hazard_hint.size), 20, HORIZONTAL_ALIGNMENT_CENTER)
	hazard_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hazard_hint.hide()
	var combat_hint := make_hint_banner(self, T.HINT_PLAY_RECT, 20)
	play_hint = combat_hint.panel
	play_hint_icon = combat_hint.icon
	play_hint_label = combat_hint.label
	var opening_hint := make_hint_banner(self, T.GUIDE_PROMPT_RECT, 22)
	guide_hint = opening_hint.panel
	guide_hint_icon = opening_hint.icon
	guide_hint_label = opening_hint.label
	set_hint_visual(guide_hint_icon, guide_hint_label, 0, art)
	guide_hint_label.text = "DRAG BACK AND RELEASE TO SMASH IT"
	gain_label = label(self, "", Rect2(0, 0, 220, 46), 34, HORIZONTAL_ALIGNMENT_CENTER)
	gain_label.modulate = CYAN
	gain_label.z_index = 1

	draft = overlay()
	draft_title = label(draft, "", T.DRAFT_TITLE, 34, HORIZONTAL_ALIGNMENT_CENTER)
	var forge_hint := make_hint_banner(draft, T.HINT_DRAFT_RECT, 19)
	draft_hint = forge_hint.panel
	draft_hint_icon = forge_hint.icon
	draft_hint_label = forge_hint.label
	draft_core_icon = art.sprite(draft, Art.CORE, 0, T.BLUEPRINT_CENTER, T.CORE_SIZE)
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
	end_cores = Control.new()
	end_cores.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_screen.add_child(end_cores)
	end_core_banner = label(end_cores, "", T.END_CORE_BANNER, 21, HORIZONTAL_ALIGNMENT_CENTER)
	for core_id in T.CORE_SLUGS.size():
		var bounds := core_rect(core_id)
		var card_btn := button(end_cores, "", bounds)
		var icon := Sprite2D.new()
		icon.position = Vector2(bounds.size.x * 0.5, 38.0)
		card_btn.add_child(icon)
		var short_lbl := label(card_btn, T.CORE_SHORT_NAMES[core_id],
			Rect2(0, 69, bounds.size.x, 22), 17, HORIZONTAL_ALIGNMENT_CENTER)
		var tag_lbl := label(card_btn, "",
			Rect2(0, 89, bounds.size.x, 17), 12, HORIZONTAL_ALIGNMENT_CENTER)
		end_core_cards.append({"button": card_btn, "icon": icon, "name": short_lbl, "tag": tag_lbl})
	end_core_info = label(end_cores, "", T.END_CORE_INFO, 17, HORIZONTAL_ALIGNMENT_CENTER)
	end_title = label(end_screen, "", T.END_TITLE, 50, HORIZONTAL_ALIGNMENT_CENTER)
	end_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	end_reason = label(end_screen, "", T.END_REASON_RECT, 24, HORIZONTAL_ALIGNMENT_CENTER)
	end_stats = label(end_screen, "", T.END_STATS, 22, HORIZONTAL_ALIGNMENT_CENTER)
	end_stats.add_theme_constant_override("line_spacing", -4)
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
	tutorial_replay = tutorial_button(end_screen, "REPLAY TUTORIAL", T.END_TUTORIAL_RECT, 22)
	tutorial_skip = tutorial_button(self, "SKIP TUTORIAL", T.TUTORIAL_SKIP_RECT, 20)
	tutorial_skip.z_index = 2
	tutorial_guide = make_hint_banner(self, Rect2(44, 154, 632, 64), 20)
	tutorial_build = make_hint_banner(draft, Rect2(36, 766, 648, 90), 18)
	tutorial_build.panel.add_theme_stylebox_override("panel", style(Color("#181521e8"), CYAN, 12, 2))
	tutorial_build.icon.position.x = 36.0
	set_hint_visual(tutorial_build.icon, tutorial_build.label, 2, art)
	tutorial_build.label.text = "FUSION: PICK A DUPLICATE WEAPON TO UPGRADE IT TO TIER II\nSYNERGY: PLACE MATCHING ALLOY PARTNERS SIDE BY SIDE"
	tutorial_draft_prompt = label(draft, "TAP ANY WEAPON CARD TO BOLT IT ONTO YOUR RIM (+350 RPM)",
		Rect2(80, 96, 560, 42), 19, HORIZONTAL_ALIGNMENT_CENTER)
	tutorial_draft_prompt.modulate = GOLD
	tutorial_draft_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_draft_prompt.add_theme_constant_override("line_spacing", -6)
	tutorial_draft_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tutorial_tap = tutorial_pill("TAP NOW!", Rect2(0, 0, 200, 48), 28, GOLD, 3)
	tutorial_note = tutorial_pill("PARRY BAR = COOLDOWN  |  MISTIMED TAP COSTS -200 RPM",
		Rect2(60, 996, 600, 38), 19, CYAN, 2)
	tutorial_launch_frame = tutorial_frame(Rect2(88, 1170, 246, 68), training_gold_outline)
	tutorial_parry_frame = tutorial_frame(Rect2(386, 1170, 246, 68), training_outline)
	for control in [tutorial_skip, tutorial_tap, tutorial_note, tutorial_launch_frame, tutorial_parry_frame]:
		control.hide()

	fps_panel = Panel.new()
	fps_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_panel.position = T.FPS_RECT.position
	fps_panel.size = T.FPS_RECT.size
	fps_panel.z_index = 40
	fps_panel.add_theme_stylebox_override("panel", style(Color("#100c15cc"), CYAN.darkened(0.35), 8, 1))
	fps_panel.hide()
	add_child(fps_panel)
	fps_label = label(fps_panel, "", Rect2(8, 0, T.FPS_RECT.size.x - 16.0, T.FPS_RECT.size.y),
		16, HORIZONTAL_ALIGNMENT_CENTER)
	fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fps_label.modulate = CYAN

func make_hint_banner(parent: Node, bounds: Rect2, font_size: int) -> Dictionary:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = bounds.position
	panel.size = bounds.size
	panel.add_theme_stylebox_override("panel", style(Color("#181521d8"), CYAN, 12, 2))
	panel.hide()
	parent.add_child(panel)
	var icon := Sprite2D.new()
	icon.position = Vector2(34.0, bounds.size.y * 0.5)
	panel.add_child(icon)
	var text_lbl := label(panel, "", Rect2(64, 2, bounds.size.x - 74.0, bounds.size.y - 4.0), font_size)
	text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.modulate = GOLD
	return {"panel": panel, "icon": icon, "label": text_lbl}

func reset(completed_hints := false, suppress_hints := false) -> void:
	hazard_hint_time = 0.0
	hazard_hint.hide()
	low_spin_clock = 0.0
	credited_gain = 0.0
	gain_label.hide()
	parry_flash = 0.0
	parry_pulse = 0.0
	refund_flash = 0.0
	player_hit_flash = 0.0
	hints_done = completed_hints
	hints_suppressed = suppress_hints
	active_play_hint = -1
	play_hint_fade = 0.0
	hint2_triggered = false
	hint2_dismissed = false
	hint2_elapsed = 0.0
	play_hint.hide()
	draft_hint.hide()
	speed_label.scale = Vector2.ONE
	launch_label.text = "LAUNCH"
	launch_label.modulate = Color.WHITE
	draft.hide()
	last_hand.clear()
	last_draft_core = -1
	end_screen.hide()
	share_status.text = ""
	set_card_ready(false)
	for icon in end_icons.get_children():
		end_icons.remove_child(icon)
		icon.queue_free()

func set_fps_enabled(enabled: bool) -> void:
	show_fps = enabled
	fps_panel.visible = enabled
	fps_elapsed = T.FPS_PERIOD
	fps_frames = 0

func complete_hints() -> void:
	hints_done = true
	draft_hint.hide()

func on_launch_refunded(_point: Vector2, chain_lesson := false) -> void:
	refund_flash = 0.65 if chain_lesson else T.REFUND_FLASH_TIME

func on_player_hit(_point: Vector2, _loss: float) -> void:
	player_hit_flash = T.PLAYER_HIT_FLASH_TIME

func on_kill_gain(point: Vector2, credited: float, aggregate := true) -> void:
	credited_gain = credited_gain + credited if aggregate else credited
	gain_elapsed = 0.0
	gain_origin = get_global_transform().affine_inverse() * point

func sync_life(dt: float) -> void:
	low_spin_clock = fposmod(low_spin_clock + dt, 1.0) if low_spin_label.visible else 0.0
	if not play_visible or gain_elapsed >= T.GAIN_START_HOLD + T.GAIN_FLIGHT + T.GAIN_END_HOLD:
		credited_gain = 0.0
	gain_label.visible = credited_gain > 0.0
	if gain_label.visible:
		var destination := Vector2(T.LIFE_RECT.position.x + rpm_fraction * T.LIFE_RECT.size.x,
			T.LIFE_RECT.position.y - gain_label.size.y * 0.5 - 4.0)
		var flight := smoothstep(T.GAIN_START_HOLD, T.GAIN_START_HOLD + T.GAIN_FLIGHT, gain_elapsed)
		gain_label.text = "+%d RPM" % roundi(credited_gain)
		gain_label.position = gain_origin.lerp(destination, flight) - gain_label.size * 0.5
		gain_elapsed += dt

func sync_hazard_hint(sim: Sim, art: Art, dt: float, seen: Array) -> int:
	if sim.phase != T.Phase.PLAY or hints_suppressed:
		hazard_hint_time = 0.0
		hazard_hint.hide()
		return NO_TARGET
	hazard_hint_time = maxf(0.0, hazard_hint_time - dt)
	var shown := NO_TARGET
	if hazard_hint_time == 0.0:
		for hazard in sim.hazards:
			var kind: int = hazard.kind
			if seen.has(kind):
				continue
			var reach: float = T.HAZARD_RADIUS[kind] + T.PLAYER_RADIUS + T.HAZARD_HINT_MARGIN
			var nearby := sim.position.distance_to(hazard.position) <= reach
			var opening_oil := kind == T.Hazard.OIL and sim.wave == 0 and not sim.boss_active and sim.sim_time >= T.OPENING_OIL_HINT_TIME
			if nearby or opening_oil:
				shown = kind
				hazard_hint_time = T.HAZARD_HINT_TIME
				hazard_hint_point = hazard.position + Vector2.DOWN * (T.HAZARD_SIZE[kind] * 0.5 + 4.0)
				hazard_hint_label.text = T.HAZARD_HINTS[kind]
				break
	hazard_hint.visible = hazard_hint_time > 0.0
	if hazard_hint.visible:
		var point := get_global_transform().affine_inverse() * art.to_global(hazard_hint_point + art.dynamic.position)
		hazard_hint.position = Vector2(clampf(point.x - hazard_hint.size.x * 0.5, 8.0,
			T.VIEW.x - hazard_hint.size.x - 8.0), point.y)
		if gain_label.visible:
			var bounds := Rect2(gain_label.position, gain_label.size.max(gain_label.get_minimum_size()))
			gain_label.position = Art.position_clear_of_hint(bounds, hazard_hint.get_rect())
		art.keep_rpm_pops_clear(hazard_hint.get_global_rect())
	return shown

func sync(sim: Sim, dt: float, guard: float, art: Art) -> void:
	var remaining := maxi(0, T.WAVE_TIME - int(sim.stage_ticks / float(T.HZ)))
	wave_label.text = "%s %d/%d" % ["BOSS" if sim.boss_active else "BOWL", sim.wave + 1, T.WAVE_COUNT]
	timer_label.text = "BOSS IN " + clock_text(remaining)
	play_visible = sim.phase == T.Phase.PLAY
	goal_panel.visible = play_visible
	goal_label.text = ("DEFEAT BOTH BOSSES" if sim.wave == 2 else "DEFEAT THE BOSS") if sim.boss_active else "SMASH ENEMIES TO KEEP SPINNING"
	score_label.text = "KILLS  %d\nPEAK  %d" % [sim.kills, roundi(sim.peak)]
	speed_label.text = str(roundi(sim.rpm))
	overdrive_label.visible = play_visible and sim.rpm > T.OVERDRIVE_RPM
	rpm_color = GOLD if sim.rpm > T.OVERDRIVE_RPM else (RED if sim.rpm <= T.DANGER_RPM else CYAN)
	low_spin_label.visible = play_visible and rpm_color == RED
	speed_label.visible = sim.phase != T.Phase.END
	spin_label.visible = play_visible
	speed_label.visible = sim.phase != T.Phase.END
	launch_label.visible = play_visible
	parry_label.visible = play_visible
	player_hit_flash = maxf(0.0, player_hit_flash - dt)
	parry_pulse = maxf(0.0, parry_pulse - dt)
	refund_flash = maxf(0.0, refund_flash - dt)
	speed_label.modulate = RED if player_hit_flash > 0.0 else rpm_color
	var pulse_scale := lerpf(1.0, T.PARRY_PULSE_SCALE, parry_pulse / T.PARRY_PULSE_TIME) if (
		parry_pulse > 0.0 and sim.phase == T.Phase.PLAY) else 1.0
	speed_label.scale = Vector2.ONE * pulse_scale
	if refund_flash > 0.0 and sim.phase == T.Phase.PLAY:
		launch_label.text = "LAUNCH READY!"
		launch_label.modulate = GOLD
	else:
		launch_label.text = "LAUNCH"
		launch_label.modulate = Color.WHITE
	rpm_fraction = sim.rpm / T.MAX_RPM
	sync_life(dt)
	launch_fraction = 1.0 - sim.launch_cd / sim.max_launch_cd()
	parry_fraction = 1.0 - sim.parry_cd / T.PARRY_COOLDOWN
	var dim := parry_flash > 0.0
	parry_flash = maxf(0.0, parry_flash - dt)
	parry_label.modulate.a = T.AIM_DIM if dim else 1.0
	if sim.phase == T.Phase.DRAFT and (not draft.visible or last_hand != sim.draft_hand
			or last_socket != sim.target_socket or last_reforge != sim.draft_rerolled
			or last_draft_core != sim.core):
		update_draft(sim, art)
	draft.visible = sim.phase == T.Phase.DRAFT
	sync_hints(sim, dt, art)
	var show_top := not draft.visible and sim.phase != T.Phase.END
	wave_label.visible = show_top
	qa_label.visible = sim.qa_run and show_top
	timer_label.visible = play_visible and not sim.boss_active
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
		boss_bar.value = hp / (T.TUTORIAL_REGENT_HP if sim.tutorial_mode else T.BOSS_HP[sim.wave])
	if sim.phase == T.Phase.END and not end_screen.visible:
		end_screen.show()
		end_title.text = result_title(sim)
		end_reason.text = result_reason(sim)
		end_seed.text = "%sSEED  %d" % ["QA RUN  |  " if sim.qa_run else "", sim.run_seed]
		var web_result := OS.has_feature("web") and not sim.qa_run
		share_card.visible = web_result
		copy_link.visible = web_result
		save_card.visible = not sim.qa_run
		end_title.modulate = GOLD if sim.won else RED
		end_stats.text = "BOSSES  %d/3\nTIME  %s\nPEAK RPM  %d\nKILLS  %d\nPARRIES  %d" % [
			sim.bosses_slain, clock_text(int(sim.sim_time)), roundi(sim.peak), sim.kills, sim.parries]
		var center_core := Sprite2D.new()
		center_core.texture = art.core_texture(sim.core)
		center_core.position = T.END_BLUEPRINT_CENTER
		if center_core.texture != null:
			center_core.scale = T.CORE_SIZE / center_core.texture.get_size()
		end_icons.add_child(center_core)
		update_slots(make_slots(end_icons, T.END_BLUEPRINT_CENTER), sim, art, -1)
	restart.disabled = guard > 0.0
	tutorial_replay.disabled = guard > 0.0
	sync_tutorial(sim, art)
	sync_fps(dt, art)
	queue_redraw()

func sync_hints(sim: Sim, dt: float, art: Art) -> void:
	if sim.tutorial_mode:
		guide_hint.hide()
		play_hint.hide()
		draft_hint.hide()
		return
	guide_hint.visible = sim.phase == T.Phase.PLAY and sim.guide_pending
	if guide_hint.visible:
		play_hint.hide()
		draft_hint.hide()
		return
	if sim.phase == T.Phase.DRAFT:
		if hint2_triggered:
			hint2_dismissed = true
		active_play_hint = -1
		play_hint.hide()
		var show_draft_hint := not hints_done and not hints_suppressed
		draft_hint.visible = show_draft_hint
		if show_draft_hint:
			set_hint_visual(draft_hint_icon, draft_hint_label, 2, art)
		return
	draft_hint.hide()
	if sim.phase != T.Phase.PLAY or sim.wave > 0 or hints_suppressed:
		active_play_hint = -1
		play_hint.hide()
		return
	var want_hint1 := sim.opening_idle_nudge and not sim.boss_active and (
		sim.launches == 0 and sim.sim_time >= T.HINT_IDLE_TIME)
	if want_hint1:
		active_play_hint = 0
		play_hint_fade = T.HINT_FADE_TIME
		set_hint_visual(play_hint_icon, play_hint_label, 0, art)
		play_hint.modulate.a = 1.0
		play_hint.show()
		return
	if not hints_done and sim.launches > 0 and not hint2_dismissed:
		if not hint2_triggered and (sim.saw_spawned or sim.boss_active or sim.unparried_hits > 0):
			hint2_triggered = true
			hint2_elapsed = 0.0
		if hint2_triggered:
			hint2_elapsed += dt
			if sim.parries >= 1 or hint2_elapsed >= T.HINT_PARRY_MAX_TIME:
				hint2_dismissed = true
			else:
				active_play_hint = 1
				play_hint_fade = T.HINT_FADE_TIME
				set_hint_visual(play_hint_icon, play_hint_label, 1, art)
				play_hint.modulate.a = 1.0
				play_hint.show()
				return
	if active_play_hint == 0:
		active_play_hint = -1
	if active_play_hint >= 0:
		play_hint_fade = maxf(0.0, play_hint_fade - dt)
		if play_hint_fade <= 0.0:
			active_play_hint = -1
			play_hint.hide()
		else:
			play_hint.modulate.a = play_hint_fade / T.HINT_FADE_TIME
	else:
		play_hint.hide()

func set_hint_visual(icon: Sprite2D, lbl: Label, step: int, art: Art) -> void:
	lbl.text = T.HINT_TEXTS[step]
	var tex := art.texture(Art.HINTS[step])
	icon.texture = tex
	icon.visible = tex != null
	if tex != null:
		icon.scale = T.HINT_ICON_SIZE / tex.get_size()

func sync_fps(dt: float, art: Art) -> void:
	if not show_fps:
		fps_panel.hide()
		return
	fps_panel.show()
	if dt > 0.0:
		fps_elapsed += dt
		fps_frames += 1
	if fps_elapsed >= T.FPS_PERIOD or fps_label.text.is_empty():
		var engine_fps := roundi(Engine.get_frames_per_second())
		var fps := roundi(fps_frames / fps_elapsed) if (fps_frames > 0 and fps_elapsed > 0.0) else (
			engine_fps if engine_fps >= 5 else T.HZ)
		fps = maxi(1, fps)
		var ms := (fps_elapsed / fps_frames) * 1000.0 if fps_frames > 0 else 1000.0 / float(fps)
		fps_label.text = "FPS %d | %.1f MS | ATLAS %d | FX %d/%d" % [
			fps, ms, art.atlas_count, art.active_fx_count(), T.PARTICLE_POOL_SIZE]
		fps_elapsed = 0.0
		fps_frames = 0

func update_end_cores(unlocked_ids: Array, equipped_id: int, newly_unlocked: Array[int],
		art: Art, locked_prompt_id := -1) -> void:
	if not newly_unlocked.is_empty():
		var names := PackedStringArray()
		for id in newly_unlocked:
			names.append(T.CORE_NAMES[id])
		end_core_banner.text = "CORE UNLOCKED: %s!" % " & ".join(names)
		end_core_banner.modulate = GOLD
	else:
		end_core_banner.text = "IDOL CORES - TAP TO EQUIP NEXT RUN"
		end_core_banner.modulate = CYAN
	for core_id in end_core_cards.size():
		var card := end_core_cards[core_id]
		var btn: Button = card.button
		var icon: Sprite2D = card.icon
		var name_lbl: Label = card.name
		var tag_lbl: Label = card.tag
		var is_unlocked := unlocked_ids.has(core_id)
		var is_equipped := core_id == equipped_id
		var tex := art.core_texture(core_id)
		icon.texture = tex
		if tex != null:
			icon.scale = T.END_CORE_ICON_SIZE / tex.get_size()
		icon.modulate = Color.WHITE if is_unlocked else Color(0.38, 0.38, 0.42, 1.0)
		var border := CYAN if is_equipped else (GOLD if is_unlocked else TRACK)
		var fill := Color("#23212f") if is_unlocked or is_equipped else Color("#1b1925")
		btn.add_theme_stylebox_override("normal", style(fill, border, 14, 3 if is_equipped else 2))
		name_lbl.modulate = CYAN if is_equipped else (GOLD if is_unlocked else Color("#8a8d9e"))
		tag_lbl.text = "EQUIPPED" if is_equipped else ("UNLOCKED" if is_unlocked else "LOCKED")
		tag_lbl.modulate = CYAN if is_equipped else (GOLD if is_unlocked else Color("#6e7182"))
	if locked_prompt_id >= 0 and locked_prompt_id < T.CORE_LOCKED_TEXT.size():
		end_core_info.text = T.CORE_LOCKED_TEXT[locked_prompt_id]
		end_core_info.modulate = GOLD
	else:
		end_core_info.text = T.CORE_TRAITS[clampi(equipped_id, 0, T.CORE_TRAITS.size() - 1)]
		end_core_info.modulate = Color.WHITE

func set_card_ready(ready: bool) -> void:
	share_card.disabled = not ready
	save_card.disabled = not ready

static func result_title(sim: Sim) -> String:
	return "GAUNTLET CLEARED!" if sim.won else "TOPPLED!"

static func result_reason(sim: Sim) -> String:
	if sim.won:
		return "YOU DEFEATED ALL 3 BOSS ENCOUNTERS."
	if sim.boss_active:
		return "RPM HIT 0 DURING THE BOWL %d BOSS FIGHT." % (sim.wave + 1)
	return "RPM HIT 0 BEFORE THE BOWL %d BOSS." % (sim.wave + 1)

func parry_feedback(result: StringName, _point: Vector2) -> void:
	if result == &"cooldown":
		parry_flash = T.PARRY_DIM_TIME
	elif result == &"success":
		parry_pulse = T.PARRY_PULSE_TIME

func _draw() -> void:
	if not play_visible:
		return
	draw_rect(T.LIFE_RECT, TRACK)
	if rpm_fraction > 0.0:
		draw_rect(Rect2(T.LIFE_RECT.position, Vector2(T.LIFE_RECT.size.x * rpm_fraction, T.LIFE_RECT.size.y)), rpm_color)
	var outline := TRACK.lightened(0.35)
	if low_spin_label.visible:
		outline = TRACK.lerp(RED, 0.55 + 0.45 * cos(low_spin_clock * TAU))
	if credited_gain > 0.0 and gain_elapsed <= T.GAIN_FLASH:
		outline = Color.WHITE
	draw_rect(T.LIFE_RECT.grow(1.0), outline, false, 2.0)
	draw_pill(T.LAUNCH_PILL, launch_fraction, pill_ready)
	draw_pill(T.PARRY_PILL, parry_fraction, pill_dimmed if parry_flash > 0.0 else pill_ready)

func draw_pill(point: Vector2, fraction: float, fill: StyleBoxFlat) -> void:
	var bounds := Rect2(point, T.PILL_SIZE)
	draw_style_box(pill_track, bounds)
	if fraction > 0.0:
		bounds.size.x *= fraction
		draw_style_box(fill, bounds)


func tutorial_button(parent: Node, title: String, bounds: Rect2, font_size: int) -> Button:
	var control := button(parent, title, bounds)
	control.add_theme_stylebox_override("normal", style(Color("#23212f"), CYAN, 12, 2))
	control.add_theme_font_size_override("font_size", font_size)
	return control

func tutorial_frame(bounds: Rect2, background: StyleBoxFlat) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = bounds.position
	panel.size = bounds.size
	panel.add_theme_stylebox_override("panel", background)
	add_child(panel)
	return panel

func tutorial_pill(title: String, bounds: Rect2, font_size: int, edge: Color, border: int) -> Label:
	var control := label(self, title, bounds, font_size, HORIZONTAL_ALIGNMENT_CENTER)
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.add_theme_color_override("font_color", GOLD)
	control.add_theme_stylebox_override("normal", style(Color("#181521f0"), edge, 18, border))
	return control

func sync_tutorial(sim: Sim, art: Art) -> void:
	var training := sim.tutorial_mode
	if not training and not tutorial_chrome_active:
		return
	tutorial_chrome_active = training
	var lesson := sim.tutorial_step
	var in_bowl := training and play_visible
	var in_draft := training and draft.visible
	var ready := sim.tutorial_ready_timer > 0.0
	var cue := sim.tutorial_cue
	var guided_boss := lesson == 5 and not sim.tutorial_boss_parried and sim.tutorial_launch_locked()
	tutorial_skip.visible = training and tutorial_can_skip
	tutorial_guide.panel.visible = in_bowl
	tutorial_build.panel.visible = in_draft
	tutorial_draft_prompt.visible = in_draft
	tutorial_tap.visible = in_bowl and cue
	tutorial_note.visible = in_bowl and lesson == 3
	tutorial_launch_frame.visible = in_bowl and lesson == 2
	tutorial_parry_frame.visible = in_bowl and (lesson == 3 or cue)
	tutorial_parry_frame.add_theme_stylebox_override("panel", training_gold_outline if cue else training_outline)
	goal_label.modulate = GOLD if cue or ready else Color.WHITE
	goal_label.add_theme_font_size_override("font_size", 32 if training and not ready else 36)
	timer_label.add_theme_font_size_override("font_size", 22 if training else T.TIMER_FONT)
	wave_label.add_theme_font_size_override("font_size", 26 if training else 27)
	wave_label.size.x = 210.0 if training else T.WAVE_LABEL.size.x
	if not training:
		return
	wave_label.text = "TUTORIAL %d/5" % lesson
	timer_label.text = "TRAINING BOWL"
	timer_label.visible = in_bowl and lesson <= 3
	score_label.hide()
	if in_draft:
		draft_title.text = "STEP 4/5 - BOLT A RIM WEAPON"
	if not in_bowl:
		return
	var instruction := ""
	match lesson:
		1:
			instruction = "DRAG BACK & RELEASE TO SMASH THE POT (+350 SPIN LIFE)"
		2:
			goal_label.text = "KILLS RELOAD YOUR LAUNCH"
			instruction = "LAUNCH BAR = RELOAD TIMER  |  KILLS REFILL IT INSTANTLY"
		3:
			goal_label.text = "TAP NOW TO PARRY!" if cue else "PARRY RED-FLASH LUNGES"
			instruction = "TAP RIGHT AS AN ENEMY FLASHES RED & LUNGES (+900 SPIN & DMG)"
			overdrive_label.hide()
		5:
			if ready:
				goal_label.text = "YOU'RE READY!"
				instruction = "STARTING REAL RUN - SURVIVE 3 BOWLS & BEAT ALL 3 BOSSES"
			elif sim.tutorial_boss_parried:
				goal_label.text = "DEFEAT THE BOSS"
				instruction = "LAUNCH & SLASH TO FINISH BONE REGENT!"
			else:
				goal_label.text = "TAP NOW TO PARRY THE BOSS!" if cue else "SKULLS ARE FUEL - DEFEAT THE BOSS"
				instruction = "BOSS FLASHING RED - TAP RIGHT AS IT CHARGES (+1200 SPIN)!" if guided_boss else "SKULLS ARE FUEL! EASY 1-HIT KILLS THAT REFUEL SPIN (+240)"
	set_hint_visual(tutorial_guide.icon, tutorial_guide.label, int(lesson == 3 or guided_boss), art)
	tutorial_guide.label.text = instruction
	tutorial_guide.panel.add_theme_stylebox_override("panel", training_ready_style if ready else training_guide_style)
	tutorial_tap.position = Vector2(sim.position.x - 100.0, clampf(sim.position.y + 76.0, 268.0, 912.0) - 24.0)

func target_at(point: Vector2, sim: Sim, guard: float) -> int:
	if sim.tutorial_mode and tutorial_can_skip and T.TUTORIAL_SKIP_RECT.has_point(point):
		return SKIP_TUTORIAL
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
		for core_id in T.CORE_SLUGS.size():
			if core_rect(core_id).has_point(point):
				return CORE_TARGET + core_id
		if restart_rect().has_point(point):
			return RESTART
		if T.END_TUTORIAL_RECT.has_point(point):
			return REPLAY_TUTORIAL
		if share_card.visible and not share_card.disabled and share_card.get_rect().has_point(point):
			return SHARE_CARD
		if save_card.visible and not save_card.disabled and save_card.get_rect().has_point(point):
			return SAVE_CARD
		if copy_link.visible and copy_link.get_rect().has_point(point):
			return COPY_LINK
	return NO_TARGET

static func core_rect(slot: int) -> Rect2:
	return Rect2(T.END_CORE_ORIGIN + Vector2(slot * T.END_CORE_STEP, 0.0), T.END_CORE_SIZE)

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
	draft_title.size = Vector2(664, 56) if sim.tutorial_mode else T.DRAFT_TITLE.size
	draft_title.add_theme_font_size_override("font_size", 32 if sim.tutorial_mode else 34)
	reforge_button.visible = not sim.tutorial_mode
	last_hand = sim.draft_hand.duplicate()
	last_socket = sim.target_socket
	last_reforge = sim.draft_rerolled
	last_draft_core = sim.core
	if draft_core_icon != null:
		draft_core_icon.texture = art.core_texture(sim.core)
		if draft_core_icon.texture != null:
			draft_core_icon.scale = T.CORE_SIZE / draft_core_icon.texture.get_size()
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
