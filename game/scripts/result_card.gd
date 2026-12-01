extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Art := preload("res://scripts/art.gd")
const Hud := preload("res://scripts/hud.gd")
const SIZE := Vector2i(720, 900)

static func render(parent: Node, sim: Sim, utc_day: String, art: Art) -> PackedByteArray:
	# Dummy rendering drivers cannot read viewport pixels.
	if DisplayServer.get_name() == "headless":
		return PackedByteArray()
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(viewport)

	var frame := Panel.new()
	frame.size = Vector2(SIZE)
	frame.add_theme_stylebox_override("panel", Hud.style(Color("#181521"), Hud.GOLD, 0, 8))
	viewport.add_child(frame)
	var banner := Hud.label(frame, "DEADSPIN", Rect2(36, 45, 648, 76), 68, HORIZONTAL_ALIGNMENT_CENTER)
	banner.modulate = Hud.GOLD
	var outcome := Hud.label(frame, Hud.result_title(sim), Rect2(36, 136, 648, 58), 42, HORIZONTAL_ALIGNMENT_CENTER)
	outcome.modulate = Hud.CYAN if sim.won else Hud.RED

	var bowl_path: String = Art.BOWLS[sim.wave]
	if art.texture(bowl_path) == null:
		bowl_path = Art.BOWLS[0]
	art.sprite(frame, bowl_path, 1, Vector2(360, 400), Vector2(390, 390))
	var build := art.top.duplicate() as Node2D
	build.position = Vector2(360, 400)
	build.rotation = -PI / 6.0
	build.scale = Vector2.ONE * 1.6
	frame.add_child(build)

	var boss_reached := sim.boss_active or sim.bosses_slain > sim.wave
	var boss: String = T.BOSS_NAMES[sim.wave] if boss_reached else (
		T.BOSS_NAMES[sim.bosses_slain - 1] if sim.bosses_slain > 0 else "NONE")
	var score := roundi(sim.peak) + 100 * sim.kills + 1000 * sim.bosses_slain
	var stats := "SCORE  %d\nBOSSES  %d/3  |  %s\nPEAK RPM  %d  |  KILLS  %d\nTIME  %s  |  PARRIES  %d" % [
		score, sim.bosses_slain, boss, roundi(sim.peak), sim.kills, Hud.clock_text(int(sim.sim_time)), sim.parries]
	Hud.label(frame, stats, Rect2(36, 610, 648, 158), 30, HORIZONTAL_ALIGNMENT_CENTER)
	var challenge := Hud.label(frame, "%s  |  SEED %d  |  %s UTC" % [
		T.CORE_NAMES[sim.core], sim.run_seed, utc_day],
		Rect2(24, 792, 672, 52), 26, HORIZONTAL_ALIGNMENT_CENTER)
	challenge.modulate = Hud.GOLD

	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	return image.save_png_to_buffer() if image != null and not image.is_empty() else PackedByteArray()
