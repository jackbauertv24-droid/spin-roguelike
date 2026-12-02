extends Control

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")
const Art := preload("res://scripts/art.gd")
const Hud := preload("res://scripts/hud.gd")
const RunSeed := preload("res://scripts/run_seed.gd")
const ResultCard := preload("res://scripts/result_card.gd")
const COPY_FALLBACK_STATUS := "Select Copy to keep the challenge link."

var sim: Sim
var run_day := ""
var run_serial := 0
var query_override := ""
var meta := RunSeed.default_meta()
var qa_hazards_seen: Array = []
var equipped_core := T.Core.BRASS
var core_chosen_in_session := false
var had_url_core := false
var qa_options := {}
var newly_unlocked_cores: Array[int] = []
var end_evaluated := false
var card_bytes := PackedByteArray()
var card_requested := false
var browser_actions: JavaScriptObject
var browser_finish: JavaScriptObject
var previous_accumulated_input := true
var direct_end_input := false
var gesture := InputState.new()
var art := Art.new()
var hud := Hud.new()
var topple := 0.0
var end_guard := 0.0
var modal_target := Hud.NO_TARGET
var pointer_phase := T.Phase.PLAY
var tutorial_finished_in_session := false
var tutorial_observer: JavaScriptObject

func _ready() -> void:
	var stamp := "dev"
	if FileAccess.file_exists("res://version.txt"):
		stamp = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	print("BUILD ", stamp)
	add_child(art)
	add_child(hud)
	hud.configure(stamp, art)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(FileAccess.get_file_as_string("res://scripts/result_share.js"), true)
		browser_actions = JavaScriptBridge.get_interface("deadspinResultShare")
		browser_finish = JavaScriptBridge.create_callback(on_browser_finish)
		if JavaScriptBridge.eval("typeof window.deadspinTutorialObserver?.update") == "function":
			tutorial_observer = JavaScriptBridge.get_interface("deadspinTutorialObserver")
	load_meta()
	equipped_core = int(meta.selected)
	restart(true)

func load_meta() -> void:
	if DisplayServer.get_name() == "headless":
		meta = RunSeed.default_meta()
		meta.tutorial_done = true
		return
	if OS.has_feature("web"):
		var raw := str(browser_actions.readMeta()) if browser_actions != null else ""
		meta = RunSeed.parse_meta(raw)
	elif FileAccess.file_exists(RunSeed.META_FILE):
		meta = RunSeed.parse_meta(FileAccess.get_file_as_string(RunSeed.META_FILE))
	else:
		meta = RunSeed.default_meta()

func save_meta() -> void:
	if DisplayServer.get_name() == "headless" or (sim != null and sim.qa_run):
		return
	var serialized := RunSeed.serialize_meta(meta)
	if OS.has_feature("web"):
		if browser_actions != null:
			browser_actions.writeMeta(serialized)
	else:
		var file := FileAccess.open(RunSeed.META_FILE, FileAccess.WRITE)
		if file != null:
			file.store_string(serialized)

func current_query() -> String:
	if not query_override.is_empty():
		return query_override
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		return str(window.location.search)
	return ""

func effective_unlocked() -> Array:
	if bool(qa_options.get("unlock", false)):
		return [T.Core.BRASS, T.Core.GLASS, T.Core.BASTION, T.Core.SURGE]
	return meta.unlocked

func restart(boot := false, replay := false) -> void:
	restore_input_mode()
	run_serial += 1
	if browser_actions != null:
		browser_actions.reset(run_serial)
	card_bytes.clear()
	card_requested = false
	newly_unlocked_cores.clear()
	end_evaluated = false
	run_day = RunSeed.utc_day(int(Time.get_unix_time_from_system()))
	var query := current_query()
	qa_options = RunSeed.parse_qa(query)
	var url_core := RunSeed.parse_core(query, RunSeed.NO_CORE)
	had_url_core = url_core != RunSeed.NO_CORE
	if not core_chosen_in_session:
		if int(qa_options.core) != RunSeed.NO_CORE:
			equipped_core = int(qa_options.core)
		elif url_core != RunSeed.NO_CORE:
			equipped_core = url_core
		else:
			equipped_core = int(meta.selected)
	sim = Sim.new(RunSeed.resolve(query, run_day), equipped_core)
	sim.apply_qa(qa_options)
	if core_chosen_in_session:
		sim.set_core(equipped_core)
	var tutorial_flag := int(qa_options.tutorial)
	var start_training: bool = replay or (boot and qa_options.bowl == 0 and qa_options.hints != 1
		and (tutorial_flag == 1 or (tutorial_flag == -1 and not meta.tutorial_done)))
	var can_skip := replay or tutorial_flag == 1 or bool(meta.tutorial_seen)
	if start_training:
		sim.start_tutorial()
		if tutorial_flag == -1 and not sim.qa_run and not meta.tutorial_seen:
			meta.tutorial_seen = true
			save_meta()
	art.reset(sim)
	var hints_flag := int(qa_options.get("hints", -1))
	var completed_hints := false if hints_flag == 1 else (true if hints_flag == 0 else bool(meta.hints_done))
	if not sim.tutorial_mode:
		sim.configure_opening(bool(meta.hints_done) or tutorial_finished_in_session, hints_flag)
	hud.reset(completed_hints or tutorial_finished_in_session, hints_flag == 0)
	hud.tutorial_can_skip = can_skip
	sim.kill_gain.connect(func(point: Vector2, credited: float) -> void:
		hud.on_kill_gain(art.to_global(point + art.dynamic.position), credited, not sim.tutorial_mode))
	hud.set_fps_enabled(bool(qa_options.get("fps", false)))
	sim.parry_feedback.connect(hud.parry_feedback)
	if sim.tutorial_mode:
		sim.tutorial_completed.connect(complete_tutorial)
		sim.parry_landed.connect(func(point: Vector2, gain: int, _boss: bool) -> void:
			hud.on_kill_gain(art.to_global(point + art.dynamic.position + Vector2(0, 62)), gain, false))
	sim.launch_refunded.connect(func(point: Vector2) -> void:
		hud.on_launch_refunded(point, sim.tutorial_mode and sim.tutorial_step == 2))
	sim.player_hit.connect(hud.on_player_hit)
	topple = 0.0
	end_guard = 0.0
	gesture.reset()
	modal_target = Hud.NO_TARGET
	if tutorial_observer != null and not sim.tutorial_mode:
		tutorial_observer.update('{"step":0}')
	refresh(0.0)

func _physics_process(delta: float) -> void:
	var previous_phase := sim.phase
	match sim.phase:
		T.Phase.PLAY:
			sim.frame(delta)
			if sim.tutorial_finished:
				restart()
				return
		T.Phase.TOPPLING:
			topple = minf(T.TOPPLE_TIME, topple + delta)
			if topple >= T.TOPPLE_TIME:
				sim.phase = T.Phase.END
		T.Phase.END:
			end_guard = Sim.countdown(end_guard, delta)
	if previous_phase == T.Phase.PLAY and sim.phase != T.Phase.PLAY:
		gesture.reset()
	if sim.phase == T.Phase.END and previous_phase != T.Phase.END:
		end_guard = T.END_GUARD

func _process(delta: float) -> void:
	refresh(delta)

func refresh(delta: float) -> void:
	var squash := smoothstep(0.0, T.TOPPLE_TIME, topple)
	if sim.phase == T.Phase.END and not end_evaluated:
		end_evaluated = true
		if not sim.qa_run:
			newly_unlocked_cores = RunSeed.evaluate_unlocks(
				meta, sim.peak, sim.kills, sim.bosses_slain, sim.parries, sim.active_alloy_count())
			if not newly_unlocked_cores.is_empty():
				save_meta()
	var end_was_hidden := not hud.end_screen.visible
	art.sync(sim, gesture, delta, squash)
	hud.sync(sim, delta, end_guard, art)
	if tutorial_observer != null and sim.tutorial_mode:
		observe_tutorial()
	var regular_hints := int(qa_options.hints) == -1 and not sim.qa_run
	var seen: Array = meta.hazards_seen if regular_hints else qa_hazards_seen
	var shown_hazard := hud.sync_hazard_hint(sim, art, delta, seen)
	if shown_hazard != Hud.NO_TARGET:
		seen.append(shown_hazard)
		if regular_hints:
			save_meta()
	if sim.phase == T.Phase.END and end_was_hidden and hud.end_screen.visible:
		hud.update_end_cores(effective_unlocked(), equipped_core, newly_unlocked_cores, art, -1)
	if sim.phase == T.Phase.END and not card_requested:
		card_requested = true
		if not sim.qa_run:
			if OS.has_feature("web"):
				previous_accumulated_input = Input.use_accumulated_input
				Input.use_accumulated_input = false
				direct_end_input = true
			prepare_card(run_serial)

func complete_tutorial() -> void:
	tutorial_finished_in_session = true
	if qa_options.tutorial == -1 and not sim.qa_run:
		meta.tutorial_seen = true
		meta.tutorial_done = true
		meta.hints_done = true
		save_meta()

func observe_tutorial() -> void:
	var targets: Array = []
	for enemy in sim.enemies:
		targets.append([enemy.kind, enemy.position.x, enemy.position.y, enemy.hp, enemy.spawning()])
	tutorial_observer.update(JSON.stringify({
		"step": sim.tutorial_step, "cue": sim.tutorial_cue, "kills": sim.kills,
		"parries": sim.parries, "ready": sim.tutorial_ready_timer > 0.0,
		"summoned": sim.tutorial_summoned_at > -INF, "bossParried": sim.tutorial_boss_parried,
		"launchReady": sim.launch_cd == 0.0 and not sim.tutorial_launch_locked(),
		"player": [sim.position.x, sim.position.y], "targets": targets,
	}))

func complete_onboarding_hints() -> void:
	hud.complete_hints()
	var hints_flag := int(qa_options.get("hints", -1))
	if not sim.qa_run and hints_flag == -1 and not bool(meta.hints_done):
		meta["hints_done"] = true
		save_meta()

func select_end_core(core_id: int) -> void:
	var unlocked_list := effective_unlocked()
	if unlocked_list.has(core_id):
		equipped_core = core_id
		core_chosen_in_session = true
		if not sim.qa_run and not had_url_core:
			meta["selected"] = core_id
			save_meta()
		hud.update_end_cores(unlocked_list, equipped_core, newly_unlocked_cores, art, -1)
	else:
		hud.update_end_cores(unlocked_list, equipped_core, newly_unlocked_cores, art, core_id)

func _exit_tree() -> void:
	restore_input_mode()

func restore_input_mode() -> void:
	if direct_end_input:
		Input.use_accumulated_input = previous_accumulated_input
		direct_end_input = false

func prepare_card(serial: int) -> void:
	var png := await ResultCard.render(self, sim, run_day, art)
	if serial != run_serial:
		return
	card_bytes = png
	hud.set_card_ready(not png.is_empty())
	if png.is_empty() and DisplayServer.get_name() != "headless":
		hud.share_status.text = "Could not generate the PNG."

func on_browser_finish(args: Array) -> void:
	if int(args[0]) != run_serial or sim.phase != T.Phase.END:
		return
	var status := str(args[1])
	if not status.is_empty() or hud.share_status.text == COPY_FALLBACK_STATUS:
		hud.share_status.text = status

func end_action(target: int) -> void:
	if target >= Hud.CORE_TARGET and target < Hud.CORE_TARGET + T.CORE_SLUGS.size():
		select_end_core(target - Hud.CORE_TARGET)
		return
	var filename := "deadspin-%d.png" % sim.run_seed
	match target:
		Hud.RESTART:
			restart()
		Hud.REPLAY_TUTORIAL:
			restart(false, true)
		Hud.SHARE_CARD:
			hud.share_status.text = "Opening share sheet..."
			if browser_actions == null:
				hud.share_status.text = "Sharing unavailable. Use Save PNG."
				return
			browser_actions.share(Marshalls.raw_to_base64(card_bytes), filename, browser_finish, run_serial)
		Hud.SAVE_CARD:
			if browser_actions != null:
				browser_actions.dismiss()
			if OS.has_feature("web"):
				JavaScriptBridge.download_buffer(card_bytes, filename, "image/png")
				hud.share_status.text = "PNG download started."
			else:
				var file := FileAccess.open("user://" + filename, FileAccess.WRITE)
				if file == null:
					hud.share_status.text = "Could not save the PNG."
					return
				file.store_buffer(card_bytes)
				hud.share_status.text = "Saved to the game's user data folder." if file.get_error() == OK else "Could not save the PNG."
		Hud.COPY_LINK:
			hud.share_status.text = "Copying challenge link..."
			if browser_actions == null:
				hud.share_status.text = "Could not open the challenge link."
				return
			browser_actions.copy(str(sim.run_seed), T.CORE_SLUGS[sim.core], browser_finish, run_serial)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		gesture.drag(event.index, event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		handle_touch(event)
		get_viewport().set_input_as_handled()

func handle_touch(event: InputEventScreenTouch) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	if event.pressed:
		if gesture.active_touch_id != -1 or not Rect2(Vector2.ZERO, T.VIEW).has_point(event.position):
			return
		gesture.press(event.index, event.position, now)
		pointer_phase = sim.phase
		modal_target = hud.target_at(event.position, sim, end_guard)
		return
	if event.index != gesture.active_touch_id:
		return
	var action := gesture.release(event.index, event.position, now, event.canceled)
	if pointer_phase != sim.phase or event.canceled:
		return
	if modal_target == Hud.SKIP_TUTORIAL:
		if gesture.max_distance < T.PULL_LOCK and hud.target_at(event.position, sim, end_guard) == modal_target:
			complete_tutorial()
			restart()
		return
	if sim.phase == T.Phase.PLAY:
		if action == InputState.Action.LAUNCH:
			var direction := gesture.direction()
			if not sim.launch(direction, gesture.strength()):
				art.blocked_launch(direction)
		elif action == InputState.Action.TAP:
			sim.tap()
			if sim.phase == T.Phase.END:
				end_guard = T.END_GUARD
		return
	if modal_target == Hud.NO_TARGET or hud.target_at(event.position, sim, end_guard) != modal_target:
		return
	if sim.phase == T.Phase.DRAFT:
		if modal_target == Hud.REFORGE:
			sim.reforge()
		elif modal_target >= Hud.SOCKET_TARGET:
			sim.select_socket(modal_target - Hud.SOCKET_TARGET)
		else:
			sim.pick(sim.draft_hand[modal_target])
			if not sim.tutorial_mode:
				complete_onboarding_hints()
	elif sim.phase == T.Phase.END:
		if modal_target != Hud.REPLAY_TUTORIAL or action == InputState.Action.TAP:
			end_action(modal_target)
