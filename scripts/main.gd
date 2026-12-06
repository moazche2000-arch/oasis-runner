extends Node3D

const World = preload("res://scripts/world.gd")
const Runner = preload("res://scripts/runner.gd")
const Pickup = preload("res://scripts/pickup.gd")
const Interface = preload("res://scripts/interface.gd")
const Sound = preload("res://scripts/audio.gd")
const Shop = preload("res://scripts/shop.gd")
const Routes = preload("res://scripts/routes.gd")
const Wardrobe = preload("res://scripts/wardrobe.gd")
const Challenges = preload("res://scripts/challenges.gd")
const CompanyIntro = preload("res://scripts/company_intro.gd")
enum Mode { MENU, COUNTDOWN, RUNNING, PAUSED, CRASHED, RESULTS, FORK_CHOICE, RESUMING }
const SAVE_PATH := "user://progress.json"
var save_path := "user://smoke-progress.json" if "--smoke" in OS.get_cmdline_user_args() else ("user://preview-progress.json" if "--capture" in OS.get_cmdline_user_args() else SAVE_PATH)
const POWER_LENGTHS := {"shield": 16.0, "magnet": 11.0, "boost": 6.0}
const POWER_FIRST_ROW := 12
const POWER_ROW_INTERVAL := 24
const VISIBLE_TRACK_AHEAD := 190.0
const FIRST_FORK := 2000.0
const FORK_MIN_INTERVAL := 2600.0
const FORK_MAX_INTERVAL := 3800.0
var mode := Mode.MENU
var world: Node3D
var runner: Node3D
var ui: Control
var audio: Node
var entities: Array[Node3D] = []
var entity_pool := {}
var entities_created := 0
var allocated_by_kind := {}
var warm_index := 0
var hud_elapsed := 0.0
var mobile_profile := OS.has_feature("mobile") or "--mobile-preview" in OS.get_cmdline_user_args()
var sparks: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var distance := 0.0
var run_seconds := 0.0
var next_fork := FIRST_FORK
var fork_active := false
var fork_choice := 0
var fork_number := 0
var route := "normal"
var fork_options := {"left": "calm", "right": "rich"}
var route_rng := RandomNumberGenerator.new()
var coins := 0
var speed := 17.0
var run_start_speed := 17.0
var stage := 1
var avoided := 0
var maneuver_serial := 0
var jump_serial := 0
var slide_serial := 0
var credited_jump := 0
var credited_slide := 0
var best_distance := 0
var bank := 0
var shop := Shop.new()
var collected_tokens := 0
var run_banked := true
var challenges := Challenges.new()
var wardrobe := Wardrobe.new()
var next_package_distance := 2500.0
var packages_spawned := 0
var run_packages := 0
var outfit_rng := RandomNumberGenerator.new()
var powers := {"shield": 0.0, "magnet": 0.0, "boost": 0.0}
var next_row_z := -60.0
var row_index := 0
var countdown := 3.0
var last_count := 4
var crash_time := 0.0
var elapsed := 0.0
var first_help := false
var forced_row_hint := false
var touch_origin := Vector2.ZERO
var touch_down := false
var active_touch := -1
var mouse_down := false
var new_record := false
var flash: ColorRect
var startup_ready := false
var intro_active := false
var company_intro_played := false

func _ready() -> void:
	get_tree().physics_interpolation = true
	rng.randomize()
	route_rng.randomize()
	outfit_rng.randomize()
	world = World.new()
	add_child(world)
	runner = Runner.new()
	add_child(runner)
	audio = Sound.new()
	add_child(audio)
	_load_data()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Interface.new()
	ui.game = self
	layer.add_child(ui)
	flash = ColorRect.new()
	flash.color = Color(1.0, 0.5, 0.3, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(flash)
	ui.start_requested.connect(start_run)
	ui.resume_requested.connect(resume_run)
	ui.home_requested.connect(go_home)
	ui.pause_requested.connect(pause_run)
	ui.audio_changed.connect(toggle_sound)
	ui.fullscreen_requested.connect(toggle_fullscreen)
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	for kind in Pickup.KINDS:
		var item := _new_entity(kind)
		item.setup(kind, 1, -250)
		_recycle_entity(item)
	_build_menu_scene()
	ui.show_menu()
	startup_ready = true
	# Old Android launchers still own boot.gd; put branding in updateable content.
	var launch_scene := get_tree().current_scene
	if launch_scene != null and (launch_scene == self or launch_scene.has_method("_begin_launch")) and "--smoke" not in OS.get_cmdline_user_args():
		play_company_intro()
	if "--capture" in OS.get_cmdline_user_args(): _capture.call_deferred()
	if "--smoke" in OS.get_cmdline_user_args():
		_smoke_test.call_deferred()

func play_company_intro() -> void:
	if company_intro_played: return
	company_intro_played = true
	intro_active = true
	set_physics_process(false)
	world.hide()
	runner.hide()
	ui.hide()
	var intro := CompanyIntro.new()
	intro.name = "CompanyIntro"
	intro.revealing_menu.connect(func():
		world.show()
		runner.show()
		ui.show())
	intro.completed.connect(func():
		intro_active = false
		set_physics_process(true))
	add_child(intro)

func _build_menu_scene() -> void:
	_clear_entities()
	_add_entity("train", 0, -33)
	_add_entity("barrier", 2, -26)
	_add_entity("gate", 0, -80)
	_add_entity("shield", 1, -39)
	for i in 13:
		_add_entity("coin", 1, -8 - i * 4.0)
	for i in 7:
		_add_entity("coin", 2, -52 - i * 4.0)

func _add_entity(kind: String, lane: int, z: float) -> Node3D:
	var item: Node3D = entity_pool[kind].pop_back() if entity_pool.has(kind) and not entity_pool[kind].is_empty() else _new_entity(kind)
	item.setup(kind, lane, z)
	item.force_update_transform()
	item.reset_physics_interpolation()
	item.visible = z >= Runner.Z - VISIBLE_TRACK_AHEAD
	entities.append(item)
	return item

func _new_entity(kind: String) -> Node3D:
	var item := Pickup.new()
	add_child(item)
	entities_created += 1
	allocated_by_kind[kind] = int(allocated_by_kind.get(kind, 0)) + 1
	return item

func _warm_pool() -> void:
	# One small allocation per idle/countdown frame, never a large burst in play.
	if warm_index >= Pickup.KINDS.size(): return
	var kind: String = Pickup.KINDS[warm_index]
	var target := 56 if kind == "coin" else (3 if kind in Pickup.OBSTACLES else (1 if kind == "package" else 2))
	if int(allocated_by_kind.get(kind, 0)) >= target:
		warm_index += 1
		return
	var item := _new_entity(kind)
	item.setup(kind, 1, -250)
	_recycle_entity(item)

func _recycle_entity(item: Node3D) -> void:
	item.hide()
	item.used = true
	if not entity_pool.has(item.kind): entity_pool[item.kind] = []
	entity_pool[item.kind].append(item)

func _clear_entities() -> void:
	for e in entities:
		_recycle_entity(e)
	entities.clear()
	for p in sparks:
		p.node.queue_free()
	sparks.clear()

func start_run() -> void:
	if intro_active: return
	_clear_entities()
	runner.reset()
	_apply_upgrades()
	distance = 0
	run_start_speed = shop.start_speed()
	var first_gap := package_gap_bounds(run_start_speed)
	next_package_distance = float(rng.randi_range(first_gap.x, first_gap.y))
	packages_spawned = 0
	run_packages = 0
	run_seconds = 0
	next_fork = FIRST_FORK
	fork_active = false
	fork_choice = 0
	fork_number = 0
	route = "normal"
	fork_options = {"left": "calm", "right": "rich"}
	world.reset_route()
	_apply_upgrades()
	coins = 0
	collected_tokens = 0
	run_banked = false
	avoided = 0
	maneuver_serial = 0
	jump_serial = 0
	slide_serial = 0
	credited_jump = 0
	credited_slide = 0
	stage = 1
	speed = run_start_speed
	powers = {"shield": 0.0, "magnet": 0.0, "boost": 0.0}
	next_row_z = -60
	row_index = 0
	first_help = false
	forced_row_hint = false
	new_record = false
	countdown = 3.0
	last_count = 4
	mode = Mode.COUNTDOWN
	touch_down = false
	active_touch = -1
	mouse_down = false
	ui.show_game()
	ui.toast_label.hide()
	flash.color.a = 0
	_spawn_ahead()
	_update_hud()

## Most rows have an open lane. Occasional full-width rows share one required
## action across all lanes, so every wall remains clearable without a power-up.
func plan_row(index: int, level: int) -> Dictionary:
	if index == 0:
		return {"safe": 2, "obstacles": [{"lane": 1, "kind": "barrier"}]}
	if index == 1:
		return {"safe": 1, "obstacles": [{"lane": 0, "kind": "gate"}]}
	if index == 2:
		return {"safe": 1, "obstacles": [{"lane": 2, "kind": "train"}]}
	var safe := rng.randi_range(0, 2)
	if index >= 6 and index % (14 if route == "calm" else 7) == 6:
		var required := "jump" if int(index / 7) % 2 == 0 else "slide"
		var variants := ["barrier", "barrels", "boulder"] if required == "jump" else ["gate", "canopy"]
		var wall: Array[Dictionary] = []
		for lane in 3:
			wall.append({"lane": lane, "kind": variants[(index + lane) % variants.size()]})
		return {"safe": -1, "route": safe, "required": required, "obstacles": wall}
	var choices := Pickup.OBSTACLES
	var obstacles: Array[Dictionary] = []
	for track in 3:
		if track == safe: continue
		if obstacles.is_empty() or (route != "calm" and rng.randf() < minf(0.96, 0.36 + level * 0.10)):
			obstacles.append({"lane": track, "kind": choices[(index - 3 + obstacles.size() * 3) % choices.size()]})
	return {"safe": safe, "obstacles": obstacles}

func road_power(index: int) -> String:
	if index < POWER_FIRST_ROW or (index - POWER_FIRST_ROW) % POWER_ROW_INTERVAL != 0: return ""
	return ["shield", "magnet", "boost"][int((index - POWER_FIRST_ROW) / POWER_ROW_INTERVAL) % 3]

func _spawn_ahead() -> void:
	while next_row_z > -220:
		var plan := plan_row(row_index, stage)
		var required: String = plan.get("required", "")
		var absolute_row := distance + Runner.Z - next_row_z
		# Clear approaches let the player read and choose without a surprise collision.
		var in_junction := absolute_row > next_fork - 105 and absolute_row < next_fork + 50
		for obstacle in ([] if in_junction else plan.obstacles):
			var item := _add_entity(obstacle.kind, obstacle.lane, next_row_z)
			item.required_action = required
		var safe: int = plan.get("route", plan.safe)
		for j in (7 if route == "rich" else 5):
			var coin := _add_entity("coin", safe, next_row_z + 10 - j * 3.7)
			if required == "jump": coin.base_height += sin(mini(j, 4) * PI / 4.0) * 1.4
		var power := road_power(row_index)
		if not power.is_empty(): _add_entity(power, safe, next_row_z + 16)
		row_index += 1
		next_row_z -= row_spacing(speed, stage)

func row_spacing(at_speed: float, _level: int, seconds: float = -1.0) -> float:
	var t := run_seconds if seconds < 0 else seconds
	# Physical gaps shrink from 36 m toward 28 m as speed also rises.
	# Even boosted speed preserves enough space for a two-lane dodge.
	var meters := 28.0 + 8.0 * exp(-t / 90.0)
	return maxf(meters, at_speed * 0.57) * (1.22 if route == "calm" else 1.0)

func roll_fork_options() -> Dictionary:
	# Exclude the active route; repeated pairs and the same reward cannot dominate.
	var pool: Array = Routes.ALL.keys()
	pool.erase(route)
	var first := route_rng.randi_range(0, pool.size() - 1)
	var left: String = pool.pop_at(first)
	var right: String = pool[route_rng.randi_range(0, pool.size() - 1)]
	return {"left": left, "right": right}

func fork_status() -> String:
	if not fork_active or mode == Mode.FORK_CHOICE: return ""
	return "مفترق بعد %s م\nستتوقف الجولة لتختار طريقك ومزاياه" % ceili(maxf(0, next_fork - distance))

func _tick_fork() -> void:
	if not fork_active and distance >= next_fork - 105:
		fork_active = true
		fork_choice = 0
		fork_options = roll_fork_options()
		world.begin_fork(Runner.Z - (next_fork - distance), fork_options)
		audio.play("power")
	if fork_active and distance >= next_fork:
		_present_fork_choice()

func _present_fork_choice() -> void:
	if mode != Mode.RUNNING: return
	mode = Mode.FORK_CHOICE
	fork_choice = 0
	touch_down = false
	active_touch = -1
	mouse_down = false
	_update_hud()
	ui.show_fork_choice()

func _choose_route(side: int) -> void:
	if mode != Mode.FORK_CHOICE or not fork_active or side not in [-1, 1]: return
	fork_choice = side
	route = fork_options.right if side > 0 else fork_options.left
	fork_number += 1
	fork_active = false
	world.choose_route(side, route)
	_apply_upgrades()
	if route == "guardian": powers.shield = maxf(powers.shield, shop.power_duration("shield"))
	if route == "calm":
		for item in entities:
			if item.is_obstacle() and item.position.z < Runner.Z - 50 and item.required_action.is_empty() and item.lane == 1: item.used = true
	next_fork += route_rng.randf_range(FORK_MIN_INTERVAL, FORK_MAX_INTERVAL)
	mode = Mode.RUNNING
	ui.overlay.hide()
	ui.last_overlay = ""
	touch_down = false
	active_touch = -1
	mouse_down = false
	_update_hud()
	var selected := Routes.info(route)
	ui.toast(selected.name + " · " + selected.perk, 4)
	audio.play("power")


func _physics_process(delta: float) -> void:
	if not startup_ready or intro_active: return
	var freeze_scene := mode in [Mode.PAUSED, Mode.FORK_CHOICE, Mode.RESUMING]
	if mode in [Mode.MENU, Mode.COUNTDOWN]: _warm_pool()
	if not freeze_scene: elapsed += delta
	flash.color.a = maxf(0, flash.color.a - delta * 1.9)
	match mode:
		Mode.MENU:
			world.advance(delta * 3.6)
			runner.tick(delta, 10, false)
			world.set_camera(delta, 0, 0, true)
			for e in entities:
				e.position.z += delta * 3.6
				var wrapped: bool = e.position.z > 19
				if wrapped: e.position.z -= 135
				e.visible = e.position.z >= Runner.Z - VISIBLE_TRACK_AHEAD
				e.animate(delta, elapsed)
				if wrapped: e.reset_physics_interpolation()
		Mode.COUNTDOWN:
			world.set_camera(delta, speed, runner.position.x)
			countdown -= delta
			var digit := ceili(countdown)
			if digit != last_count and digit > 0:
				last_count = digit
				ui.countdown_label.text = ui.ar(digit)
				audio.play("count")
			if countdown <= 0:
				mode = Mode.RUNNING
				_update_hud()
				ui.countdown_label.text = ""
				ui.toast("المس الشاشة واسحب إصبعك لتغيير المسار", 4.0)
		Mode.RUNNING:
			_tick_run(delta)
		Mode.RESUMING:
			countdown = maxf(0.0, countdown - delta)
			var digit := maxi(1, ceili(countdown - 0.00001))
			if digit != last_count:
				last_count = digit
				ui.countdown_label.text = ui.ar(digit)
				audio.play("count")
			if countdown <= 0.00001:
				countdown = 0.0
				mode = Mode.RUNNING
				ui.clear_countdown()
				_update_hud()
		Mode.CRASHED:
			crash_time += delta
			world.set_camera(delta, 0, runner.position.x)
			if crash_time > 0.8:
				mode = Mode.RESULTS
				ui.show_results(int(distance), coins, avoided, new_record)
	_tick_sparks(0 if freeze_scene else delta)

func _tick_run(delta: float) -> void:
	if mode != Mode.RUNNING: return
	if distance >= next_fork:
		_tick_fork()
		return
	for k in powers:
		powers[k] = maxf(0, powers[k] - delta)
	run_seconds += delta
	var next_stage := 1 + int(run_seconds / 24.0)
	if next_stage != stage:
		stage = next_stage
		ui.toast("المرحلة %s   /   السرعة ترتفع!" % stage, 3)
		audio.play("power")
	var target_speed := natural_speed()
	if powers.boost > 0: target_speed += 9.0
	speed = move_toward(speed, target_speed, delta * 9)
	var amount := minf(speed * delta, maxf(0, next_fork - distance))
	distance += amount
	_challenge_event("distance", amount)
	world.advance(amount)
	runner.tick(delta, speed, powers.shield > 0 or powers.boost > 0)
	var heading := -atan(World.TrackVisual.offset_at(-18) / 22.0)
	runner.rotation.y = lerp_angle(runner.rotation.y, heading, minf(1, delta * 5))
	world.set_camera(delta, speed, runner.position.x)
	next_row_z += amount
	_spawn_ahead()
	_tick_package_spawn()
	for e in entities:
		if e.used: continue
		e.position.z += amount
		e.visible = e.position.z >= Runner.Z - VISIBLE_TRACK_AHEAD
		if not forced_row_hint and not e.required_action.is_empty() and Runner.Z - e.position.z > 0 and Runner.Z - e.position.z < speed * 2.0:
			forced_row_hint = true
			ui.toast("اقفز! الحواجز تسد كل المسارات" if e.required_action == "jump" else "انزلق! البوابات تسد كل المسارات", 2.0)
		e.animate(delta, elapsed)
		if not e.is_obstacle():
			_tick_pickup(e, delta)
		else:
			_tick_obstacle(e)
			if mode != Mode.RUNNING: break
	for i in range(entities.size() - 1, -1, -1):
		var e := entities[i]
		if e.used or e.position.z > 22:
			entities.remove_at(i)
			_recycle_entity(e)
	hud_elapsed += delta
	if hud_elapsed >= 0.10:
		hud_elapsed = 0
		_update_hud()
	if distance > 135 and not first_help:
		first_help = true
		ui.toast("الأدوات المضيئة تساعدك   /   اجمعها في طريقك", 3)
	if mode == Mode.RUNNING: _tick_fork()

func natural_speed() -> float:
	return minf(44.0, run_start_speed + run_seconds * 0.17)

func package_gap_bounds(at_speed: float) -> Vector2i:
	# About one extra kilometre per 22 km/h. Brief tool boosts do not change this.
	var tier := clampi(int(floorf((at_speed - 17.0) / 6.0)), 0, 4)
	var minimum := 2000 + tier * 1000
	return Vector2i(minimum, minimum + 1000)

func _tick_package_spawn() -> void:
	if distance + 110.0 < next_package_distance: return
	var z := Runner.Z - (next_package_distance - distance)
	var first_lane := rng.randi_range(0, 2)
	var lane := first_lane
	var best_score := 100000
	for step in 3:
		var candidate := (first_lane + step) % 3
		var score := 0
		for e in entities:
			if not e.used and e.lane == candidate and e.is_obstacle() and absf(e.position.z - z) < e.half_length + 8.0: score += 1
		if score < best_score:
			best_score = score
			lane = candidate
	# Keep the rare gift accessible even when its distance matches a full wall.
	for e in entities:
		if e.lane == lane and absf(e.position.z - z) < e.half_length + 8.0: e.used = true
	_add_entity("package", lane, z)
	packages_spawned += 1
	# Missing one never produces a replacement; the next interval still advances.
	var gap := package_gap_bounds(natural_speed())
	next_package_distance += float(rng.randi_range(gap.x, gap.y))

func open_clothing_pack() -> void:
	if mode not in [Mode.MENU, Mode.RESULTS]: return
	var result := wardrobe.open_pack(outfit_rng)
	if result.is_empty(): return
	save_data()
	audio.play("power")
	ui.show_pack_reveal(result)

func equip_clothing(id: String) -> void:
	if mode not in [Mode.MENU, Mode.RESULTS] or not wardrobe.equip(id): return
	runner.set_outfit(id)
	save_data()
	audio.play("click")
	ui.show_shop(ui.shop_return, "clothes")

func _tick_pickup(e: Node3D, delta: float) -> void:
	if e.used: return
	var dx: float = absf(e.position.x - runner.position.x)
	var dz: float = e.position.z - Runner.Z
	var magnetic: bool = e.kind == "coin" and (powers.magnet > 0 or route == "magnetic") and dz > -15 and dz < 3
	if magnetic:
		e.position.x = move_toward(e.position.x, runner.position.x, delta * 26)
		e.base_height = move_toward(e.base_height, 1.15 + runner.height, delta * 15)
		dx = absf(e.position.x - runner.position.x)
	if absf(dz) < 1.05 and dx < 0.95:
		if e.kind == "coin" and absf(e.base_height - (1.15 + runner.height)) > 1.10 and not magnetic:
			return
		if e.kind == "package" and runner.height > 1.15: return
		e.used = true
		if e.kind == "package":
			wardrobe.collect_pack()
			run_packages += 1
			save_data()
			audio.play("power")
			ui.toast("باكج ملابس! افتحه بعد الجولة", 3)
		elif e.kind == "coin":
			collected_tokens += 1
			coins += shop.coin_value(collected_tokens) * (2 if route == "rich" else 1)
			_challenge_event("coins")
			audio.play("coin")
			_burst(e.position + Vector3(0, e.base_height, 0), "ffcd75", 4)
		else:
			powers[e.kind] = shop.power_duration(e.kind)
			audio.play("power")
			var names := {"shield": "درع الحماية   /   يحميك من صدمة واحدة", "magnet": "مغناطيس   /   العملات تجيك من كل المسارات", "boost": "اندفاع   /   سرعة وحماية كاملة"}
			ui.toast(names[e.kind], 3)
			_burst(e.position + Vector3(0, 1.5, 0), "78e8d5", 12)

func _tick_obstacle(e: Node3D) -> void:
	var dz: float = e.position.z - Runner.Z
	var in_depth: bool = absf(dz) < e.half_length + 0.34
	var in_lane: bool = absf(e.position.x - runner.position.x) < (1.65 if not e.required_action.is_empty() else 1.18)
	if in_depth and in_lane and e.hits(runner.height, runner.slide_left > 0):
		e.invalid_clearance = true
		if runner.invulnerable > 0: return
		if powers.boost > 0 or powers.shield > 0:
			if powers.boost <= 0: powers.shield = 0
			runner.invulnerable = 1.25
			e.used = true
			avoided += 1
			_challenge_event("avoided")
			_burst(e.position + Vector3(0, 1.5, 0), "79e8d2", 16)
			audio.play("power")
			flash.color = Color(0.4, 1.0, 0.85, 0.18)
			return
		_end_run()
		return
	if in_lane and absf(dz) < 0.55 and not e.invalid_clearance and e.clearance_action.is_empty():
		if e.kind in ["barrier", "barrels", "boulder"] and jump_serial > 0 and not e.hits(runner.height, false):
			e.clearance_action = "jump"
			e.clearance_serial = jump_serial
		elif e.kind in ["gate", "canopy"] and slide_serial > 0 and runner.slide_left > 0 and not e.hits(runner.height, true):
			e.clearance_action = "slide"
			e.clearance_serial = slide_serial
	if not e.passed and dz > e.half_length + 0.5:
		e.passed = true
		_credit_clearance(e)
		avoided += 1
		_challenge_event("avoided")

func _credit_clearance(e: Node3D) -> void:
	if e.invalid_clearance: return
	if e.clearance_action == "jump" and e.clearance_serial > credited_jump:
		credited_jump = e.clearance_serial
		_challenge_event("jumps")
	elif e.clearance_action == "slide" and e.clearance_serial > credited_slide:
		credited_slide = e.clearance_serial
		_challenge_event("slides")

func _challenge_event(event: String, amount: float = 1.0) -> void:
	if mode != Mode.RUNNING: return
	var reward: int = challenges.advance(event, amount)
	if reward > 0:
		if route == "rewards": reward = ceili(reward * 1.5)
		bank += reward
		save_data()
		ui.toast("تحدّي مكتمل! +%s عملة · التحدّي التالي أصعب" % reward, 3)
		audio.play("power")
		_update_hud()

func _update_hud() -> void:
	ui.update_hud(distance, coins, speed, stage, powers, challenges.description(), challenges.progress / challenges.target())

func wallet_total() -> int:
	return bank + (0 if run_banked else coins)

func _end_run() -> void:
	if mode != Mode.RUNNING: return
	mode = Mode.CRASHED
	crash_time = 0
	runner.crash()
	audio.play("hit")
	flash.color = Color(1, 0.35, 0.18, 0.38)
	_burst(runner.position + Vector3(0, 1, 0), "ffa277", 14)
	shop.lose_round_tools()
	for kind in powers: powers[kind] = 0.0
	_update_hud()
	_bank_run()

func _bank_run() -> void:
	if run_banked: return
	run_banked = true
	new_record = int(distance) > best_distance
	best_distance = maxi(best_distance, int(distance))
	bank += coins
	coins = maxi(0, coins)
	save_data()

func _apply_upgrades() -> void:
	runner.jump_impulse = shop.jump_impulse() + (0.9 if route == "agile" else 0.0)
	runner.slide_duration = shop.slide_duration() + (0.20 if route == "agile" else 0.0)

func use_inventory_tool(kind: String) -> void:
	if mode != Mode.RUNNING or powers.get(kind, 0.0) > 0: return
	if kind == "magnet" and route == "magnetic":
		ui.toast("جذب العملات يعمل بالفعل في هذا الطريق", 2)
		return
	if not shop.consume_tool(kind): return
	powers[kind] = shop.power_duration(kind)
	save_data()
	_update_hud()
	ui.toast({"shield": "خوذة البيضة تحميك الآن", "magnet": "وجبة العملات جاهزة", "boost": "تمسّك! الفلفل اشتغل"}[kind], 2)
	audio.play("power")

func buy_shop_item(id: String) -> void:
	if mode not in [Mode.MENU, Mode.RESULTS]: return
	var result := shop.purchase(id, bank)
	if result.ok:
		bank = result.balance
		_apply_upgrades()
		save_data()
		audio.play("power")
	ui.shop_feedback = result.message
	ui.show_shop(ui.shop_return, ui.shop_tab)

func pause_run() -> void:
	if mode not in [Mode.RUNNING, Mode.COUNTDOWN, Mode.RESUMING]: return
	mode = Mode.PAUSED
	touch_down = false
	active_touch = -1
	mouse_down = false
	ui.show_pause()

func resume_run() -> void:
	if mode != Mode.PAUSED: return
	mode = Mode.RESUMING
	countdown = 3.0
	last_count = 3
	touch_down = false
	active_touch = -1
	mouse_down = false
	flash.color.a = 0
	_update_hud()
	ui.show_resume_countdown()
	audio.play("count")

func go_home() -> void:
	if mode == Mode.FORK_CHOICE: return
	if mode in [Mode.RUNNING, Mode.PAUSED, Mode.COUNTDOWN, Mode.RESUMING]: _bank_run()
	mode = Mode.MENU
	runner.reset()
	_build_menu_scene()
	ui.show_menu()

func action(which: String) -> void:
	if mode != Mode.RUNNING: return
	var performed := false
	match which:
		"left": performed = runner.switch_lane(-1)
		"right": performed = runner.switch_lane(1)
		"jump": performed = runner.jump()
		"slide": performed = runner.slide()
	if performed:
		if which in ["jump", "slide"]:
			maneuver_serial += 1
			if which == "jump": jump_serial = maneuver_serial
			else: slide_serial = maneuver_serial
		audio.play("move" if which in ["left", "right"] else which)

func _input(event: InputEvent) -> void:
	# Gestures are read over the whole play surface, including score panels.
	# Buttons own their touches, so using an item cannot also steer the ostrich.
	if mode != Mode.RUNNING: return
	if event is InputEventScreenTouch:
		if event.pressed and active_touch == -1:
			if ui.is_hud_button_at(event.position): return
			touch_origin = event.position
			touch_down = true
			active_touch = event.index
		elif not event.pressed and event.index == active_touch:
			if touch_down and not event.canceled: _swipe(event.position - touch_origin)
			touch_down = false
			active_touch = -1
	if event is InputEventScreenDrag and touch_down and event.index == active_touch:
		if (event.position - touch_origin).length() > 44:
			_swipe(event.position - touch_origin)
			touch_down = false

func _unhandled_input(event: InputEvent) -> void:
	if intro_active: return
	if mode == Mode.FORK_CHOICE: return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		match key:
			KEY_F11: toggle_fullscreen()
			KEY_M: toggle_sound()
			KEY_ESCAPE, KEY_P:
				if ui.overlay.visible and ui.last_overlay in ["shop", "pack", "clothing"]:
					ui.close_shop()
				elif ui.overlay.visible and mode == Mode.MENU:
					ui.overlay.hide()
				elif mode == Mode.PAUSED: resume_run()
				else: pause_run()
			KEY_ENTER, KEY_KP_ENTER:
				if mode in [Mode.MENU, Mode.RESULTS] and ui.last_overlay not in ["shop", "pack", "clothing"]: start_run()
			KEY_LEFT, KEY_A: action("left")
			KEY_RIGHT, KEY_D: action("right")
			KEY_UP, KEY_W, KEY_SPACE: action("jump")
			KEY_DOWN, KEY_S: action("slide")
	if mode == Mode.RESUMING: return
	if event is InputEventMouseButton and not OS.has_feature("mobile") and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			touch_origin = event.position
			mouse_down = true
		elif mouse_down:
			_swipe(event.position - touch_origin)
			mouse_down = false
	if event is InputEventMouseMotion and not OS.has_feature("mobile") and mouse_down and (event.position - touch_origin).length() > 44:
		_swipe(event.position - touch_origin)
		mouse_down = false

func _swipe(v: Vector2) -> void:
	if v.length() < 30: return
	if absf(v.x) > absf(v.y): action("right" if v.x > 0 else "left")
	else: action("slide" if v.y > 0 else "jump")

func toggle_sound() -> void:
	var enable: bool = audio.muted or not audio.effects_enabled
	audio.muted = not enable
	audio.effects_enabled = enable
	audio.apply()
	ui.refresh_audio()
	save_data()

func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(ui): pause_run()
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(ui):
		pause_run()
		save_data()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(ui):
		if mode == Mode.FORK_CHOICE: return
		if ui.overlay.visible and ui.last_overlay == "shop": ui.close_shop()
		elif mode in [Mode.RUNNING, Mode.COUNTDOWN, Mode.RESUMING]: pause_run()
		elif mode == Mode.PAUSED: resume_run()
		elif mode == Mode.RESULTS: go_home()
		elif ui.overlay.visible: ui.overlay.hide()
		else: get_tree().quit()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if mode in [Mode.RUNNING, Mode.PAUSED, Mode.COUNTDOWN, Mode.FORK_CHOICE, Mode.RESUMING]: _bank_run()
		get_tree().quit()

func _burst(pos: Vector3, color: String, count: int) -> void:
	if mobile_profile and count <= 4: return
	count = mini(count, 4 if mobile_profile else 12)
	count = mini(count, maxi(0, (10 if mobile_profile else 32) - sparks.size()))
	for i in count:
		var mesh := World.Art.box(self, pos, Vector3.ONE * rng.randf_range(0.06, 0.14), color, true)
		sparks.append({"node": mesh, "velocity": Vector3(rng.randf_range(-3, 3), rng.randf_range(1, 5), rng.randf_range(-2, 3)), "life": rng.randf_range(0.3, 0.65)})

func _tick_sparks(delta: float) -> void:
	for i in range(sparks.size() - 1, -1, -1):
		var p := sparks[i]
		p.life -= delta
		p.velocity.y -= delta * 10
		p.node.position += p.velocity * delta
		p.node.rotate_y(delta * 5)
		p.node.scale = Vector3.ONE * maxf(0.01, p.life * 2)
		if p.life <= 0:
			p.node.queue_free()
			sparks.remove_at(i)

func _read_save(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
		return parser.data
	return null

func _load_data() -> void:
	var raw: Variant = null
	for candidate in [save_path, save_path + ".bak"]:
		raw = _read_save(candidate)
		if raw is Dictionary: break
	if not raw is Dictionary: return
	best_distance = maxi(0, int(raw.get("best", 0)))
	bank = maxi(0, int(raw.get("bank", 0)))
	shop.load_data(raw.get("shop", {}))
	challenges.load_data(raw.get("challenges", {}))
	wardrobe.load_data(raw.get("wardrobe", {}))
	runner.set_outfit(wardrobe.equipped)
	_apply_upgrades()
	audio.muted = bool(raw.get("muted", false))
	audio.effects_enabled = bool(raw.get("effects", true))
	audio.apply()

func save_data() -> void:
	var temporary := save_path + ".tmp"
	var f := FileAccess.open(temporary, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"version": 6, "best": best_distance, "bank": bank, "shop": shop.data(), "challenges": challenges.data(), "wardrobe": wardrobe.data(),
		"muted": audio.muted, "effects": audio.effects_enabled}))
	f.flush()
	var valid := f.get_error() == OK
	f.close()
	if not valid: return
	if FileAccess.file_exists(save_path):
		# Retain only valid saves as the recovery copy.
		if _read_save(save_path) is Dictionary:
			DirAccess.remove_absolute(save_path + ".bak")
			if DirAccess.rename_absolute(save_path, save_path + ".bak") != OK: return
		else: DirAccess.remove_absolute(save_path)
	if DirAccess.rename_absolute(temporary, save_path) != OK:
		push_warning("Could not finish saving the game; previous wallet remains in the backup.")

func _smoke_test() -> void:
	# Explicit developer-only integration probe, never used during normal play.
	var save_best := best_distance
	var save_bank := bank
	var save_shop := shop.data()
	var save_challenges := challenges.data()
	var save_muted: bool = audio.muted
	shop = Shop.new()
	challenges = Challenges.new()
	_apply_upgrades()
	var verified := 0
	var seen_obstacles := {}
	var pickup_count := 0
	var last_pickup := -100
	for index in 1000:
		if not road_power(index).is_empty():
			assert(index >= 12 and index - last_pickup >= 24, "Road power-ups are too frequent")
			last_pickup = index
			pickup_count += 1
	assert(pickup_count == 42, "Power-up density should be roughly a quarter of the previous density")
	for level in range(1, 6):
		for row in 200:
			var plan := plan_row(row, level)
			var required: String = plan.get("required", "")
			if not required.is_empty(): assert(plan.safe == -1 and plan.obstacles.size() == 3)
			for obstacle in plan.obstacles:
				if required.is_empty(): assert(obstacle.lane != plan.safe, "An ordinary row lost its open lane")
				seen_obstacles[obstacle.kind] = true
			verified += 1
	assert(seen_obstacles.size() == 7, "Obstacle selection did not include every variant")
	for kind in ["boulder", "barrels", "canopy", "cart"]:
		var obstacle := _add_entity(kind, 1, -30)
		assert(obstacle.is_obstacle() and obstacle.hits(0, false))
		if kind in ["boulder", "barrels"]: assert(not obstacle.hits(1.5, false))
		if kind == "canopy": assert(not obstacle.hits(0, true))
		if kind == "cart": assert(obstacle.hits(2, true))
		assert(obstacle.appearance.get_script() == null, "A pickup regenerated geometry during play")
	start_run()
	mode = Mode.RUNNING
	assert(is_equal_approx(runner.model.global_position.z, runner.position.z), "Baked mount moved outside the player position")
	_clear_entities()
	next_row_z = -10000
	action("right")
	for i in 20: runner.tick(1.0 / 60, 17, false)
	assert(runner.lane == 2 and absf(runner.position.x - 3) < 0.01)
	action("left")
	action("jump")
	for i in 20: runner.tick(1.0 / 60, 17, false)
	assert(runner.height > 1.3, "Jump did not clear the barrier")
	var barrier := _add_entity("barrier", 1, Runner.Z)
	assert(not barrier.hits(runner.height, false))
	runner.reset()
	action("slide")
	var gate := _add_entity("gate", 1, Runner.Z)
	assert(not gate.hits(0, runner.slide_left > 0))
	assert(gate.hits(0, false))
	for i in 18: runner.tick(1.0 / 60, 17, false)
	assert(runner.saucer.visible and runner.neck.rotation.x < -1.0 and runner.rider.rotation.x < -1.0, "Ostrich slide pose did not activate")
	_clear_entities()
	runner.reset()
	var c := _add_entity("coin", 1, Runner.Z)
	_tick_pickup(c, 1.0 / 60)
	assert(coins == 1 and c.used)
	var s := _add_entity("shield", 1, Runner.Z)
	_tick_pickup(s, 1.0 / 60)
	assert(powers.shield > 0)
	var train := _add_entity("train", 1, Runner.Z)
	_tick_obstacle(train)
	assert(train.used and mode == Mode.RUNNING and powers.shield == 0)
	runner.invulnerable = 0
	var m := _add_entity("magnet", 1, Runner.Z)
	_tick_pickup(m, 0.016)
	assert(powers.magnet > 0)
	var b := _add_entity("boost", 1, Runner.Z)
	_tick_pickup(b, 0.016)
	assert(powers.boost > 0)
	var shieldless := _add_entity("train", 1, Runner.Z)
	_tick_obstacle(shieldless)
	assert(mode == Mode.RUNNING and shieldless.used)
	powers.boost = 0
	runner.invulnerable = 0
	var fatal := _add_entity("train", 1, Runner.Z)
	_tick_obstacle(fatal)
	assert(mode == Mode.CRASHED)
	# Exercise actual moving collision volumes, attraction, pause, and progression.
	start_run()
	mode = Mode.RUNNING
	_clear_entities()
	next_row_z = -10000
	powers.magnet = 8
	var attracted := _add_entity("coin", 0, Runner.Z - 12)
	for i in 46:
		_tick_run(1.0 / 60)
		if attracted.used: break
	assert(coins == 1, "Magnet failed to collect an adjacent-lane coin")
	var paused_distance := distance
	var paused_power: float = powers.magnet
	pause_run()
	for i in 10: _physics_process(1.0 / 60)
	assert(distance == paused_distance and powers.magnet == paused_power, "Pause advanced the run")
	resume_run()
	assert(mode == Mode.RESUMING and not ui.overlay.visible)
	for i in 180: _physics_process(1.0 / 60)
	assert(mode == Mode.RUNNING and distance == paused_distance and powers.magnet == paused_power)
	# Touch gestures must trigger once per finger movement, with a fresh gesture
	# required for another lane change. Android Back pauses and resumes the run.
	runner.reset()
	var finger := InputEventScreenTouch.new()
	finger.index = 0
	finger.pressed = true
	finger.position = Vector2(800, 400)
	_input(finger)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(900, 400)
	_input(drag)
	assert(runner.lane == 2 and not touch_down, "Touch lane change failed")
	drag.position = Vector2(1000, 400)
	_input(drag)
	assert(runner.lane == 2, "A single gesture triggered twice")
	finger.pressed = false
	_input(finger)
	finger.pressed = true
	finger.position = Vector2(800, 400)
	_input(finger)
	drag.position = Vector2(670, 400)
	_input(drag)
	assert(runner.lane == 1, "Touch left swipe failed")
	finger.pressed = false
	_input(finger)
	finger.pressed = true
	finger.position = Vector2(800, 500)
	_input(finger)
	drag.position = Vector2(800, 370)
	_input(drag)
	assert(runner.velocity_y > 0, "Touch jump failed")
	runner.reset()
	finger.pressed = false
	_input(finger)
	finger.pressed = true
	finger.position = Vector2(800, 400)
	_input(finger)
	drag.position = Vector2(800, 550)
	_input(drag)
	assert(runner.slide_left > 0, "Touch slide failed")
	_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(mode == Mode.PAUSED, "Android Back did not pause")
	_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(mode == Mode.RESUMING and countdown == 3.0, "Android Back bypassed the resume countdown")
	start_run()
	mode = Mode.RUNNING
	audio.muted = true
	var peak_entities := 0
	for frame in 13200:
		if mode == Mode.FORK_CHOICE:
			ui.fork_buttons["right" if fork_number % 2 == 0 else "left"].pressed.emit()
		var blocked := [false, false, false]
		var nearest: Node3D
		var nearest_distance := INF
		for entity in entities:
			if entity.is_obstacle() and not entity.used and entity.position.z > Runner.Z - 22 and entity.position.z < Runner.Z + entity.half_length + 1:
				var gap: float = Runner.Z - entity.position.z
				if gap < nearest_distance:
					nearest_distance = gap
					nearest = entity
		if nearest:
			for entity in entities:
				if entity.is_obstacle() and not entity.used and absf(entity.position.z - nearest.position.z) < 1:
					blocked[entity.lane] = true
		if blocked[runner.lane]:
			for candidate in 3:
				if not blocked[candidate]:
					runner.lane = candidate
					break
		if nearest and nearest_distance > 0 and nearest_distance < speed * 0.38:
			if nearest.required_action == "jump" and runner.height <= 0.03: action("jump")
			elif nearest.required_action == "slide" and runner.slide_left < 0.12: action("slide")
		_tick_run(1.0 / 60)
		assert(mode in [Mode.RUNNING, Mode.FORK_CHOICE], "Run with required jumps/slides crashed at %s m" % int(distance))
		peak_entities = maxi(peak_entities, entities.size())
	assert(stage >= 5 and speed >= 35, "Difficulty did not reach the final stage")
	assert(peak_entities < 170, "Entity cleanup failed")
	assert(coins > 25 and avoided > 20 and challenges.completed >= 3, "Long-run rewards failed")
	assert(entities_created < 190, "The scene pool grew without bound during a long run")
	print("Long-run: %s m, stage %s, %s coins, %s avoided, peak %s entities." % [int(distance), stage, coins, avoided, peak_entities])
	coins = 80
	run_banked = false
	var bank_before_death := bank
	var tasks_before_death := challenges.data()
	_end_run()
	var credited := bank
	assert(credited == bank_before_death + 80, "Death reset the existing wallet")
	assert(challenges.data() == tasks_before_death, "Death reset challenge difficulty or progress")
	_bank_run()
	assert(bank == credited, "A run was credited twice")
	_physics_process(1.0)
	assert(mode == Mode.RESULTS)
	start_run()
	assert(wallet_total() == credited and ui.coins_label.text.contains(ui.ar(credited)), "New round reset the displayed total wallet")
	countdown = 0
	_physics_process(0.016)
	coins = 17
	_update_hud()
	assert(wallet_total() == credited + 17 and ui.coins_label.text.contains(ui.ar(credited + 17)))
	_end_run()
	assert(bank == credited + 17 and wallet_total() == bank, "Two rounds did not accumulate, or coins were counted twice")
	save_data()
	var interrupted := FileAccess.open(save_path, FileAccess.WRITE)
	interrupted.store_string("{interrupted")
	interrupted.close()
	bank = 0
	_load_data()
	assert(bank == credited + 17, "Wallet backup did not recover an interrupted save")
	save_data()
	_physics_process(1.0)
	bank = 200000
	ui.show_shop("results")
	buy_shop_item("jump")
	assert(bank == 185000 and shop.levels.jump == 1 and is_equal_approx(runner.jump_impulse, 11.35))
	buy_shop_item("shield")
	var full_bag_balance := bank
	buy_shop_item("magnet_pack")
	assert(bank == full_bag_balance and shop.stock_total() == 1, "Buying a second tool bypassed the starter bag")
	buy_shop_item("bag")
	buy_shop_item("magnet_pack")
	buy_shop_item("bag")
	buy_shop_item("boost")
	assert(bank == 144250 and shop.stock_total() == 3 and shop.capacity() == 4)
	var recovered := Shop.new()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	recovered.load_data(saved.shop)
	assert(recovered.data() == shop.data(), "Store purchases were not saved")
	ui.close_shop()
	assert(ui.last_overlay == "results")
	start_run()
	use_inventory_tool("shield")
	assert(shop.stock.shield == 1 and powers.shield == 0, "Countdown used a stored tool")
	go_home()
	assert(shop.stock.shield == 1, "Cancelled countdown consumed a tool")
	start_run()
	countdown = 0
	_physics_process(0.016)
	assert(mode == Mode.RUNNING and shop.stock_total() == 3)
	for button in ui.tool_buttons.values():
		assert(button.size.x == 84 and button.position.x + ui.inventory.position.x > ui.size.x * 0.75, "Tool icons are not smaller and on the right")
	assert(powers.shield == 0 and powers.magnet == 0 and powers.boost == 0, "Stored tools activated automatically")
	pause_run()
	use_inventory_tool("shield")
	assert(shop.stock.shield == 1, "Paused game consumed a tool")
	resume_run()
	for i in 180: _physics_process(1.0 / 60)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = ui.tool_buttons.shield.get_global_rect().get_center()
	_input(touch)
	assert(active_touch == -1 and not touch_down, "Inventory button started a lane swipe")
	ui.tool_buttons.shield.pressed.emit()
	assert(shop.stock.shield == 0 and powers.shield > 0 and powers.magnet == 0 and powers.boost == 0)
	assert(not ui.tool_buttons.shield.visible and ui.tool_buttons.magnet.visible)
	assert(shop.purchase("shield", 100000).ok)
	use_inventory_tool("shield")
	assert(shop.stock.shield == 1, "Repeated activation wasted another tool while its effect was active")
	use_inventory_tool("magnet")
	assert(shop.stock.magnet == 0 and powers.magnet > 0 and shop.stock.boost == 1)
	var saved_inventory = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	assert(saved_inventory.shop.stock.magnet == 0 and saved_inventory.shop.stock.boost == 1, "Manual use was not saved immediately")
	_clear_entities()
	var owned_levels: Dictionary = shop.levels.duplicate()
	_end_run()
	assert(shop.stock_total() == 0 and shop.levels == owned_levels, "Death must remove tools and retain permanent upgrades")
	var death_save = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	assert(death_save.shop.stock.shield == 0 and death_save.shop.stock.boost == 0, "Lost tools reappear after loading the save")
	start_run()
	assert(shop.stock_total() == 0 and shop.levels == owned_levels, "Lost tools returned next round or upgrades were lost")
	ui.show_shop("results", "tools")
	assert(ui.modal.get_node("ToolsDeathWarning").text.contains("حتى لو لم تستخدمها"), "Store must warn about unused tools being lost")
	assert(ui.ar(1234567890) == "١٢٣٤٥٦٧٨٩٠")
	var foreign := RegEx.new()
	foreign.compile("[A-Za-z←→↑↓↻]")
	for screen in ["help", "pause", "settings", "results"]:
		match screen:
			"help": ui.show_help()
			"pause": ui.show_pause()
			"settings": ui.show_settings()
			"results": ui.show_results(100, 5, 7, false)
		for control in ui.find_children("*", "Control", true, false):
			if control is Label or control is Button:
				assert(foreign.search(control.text) == null, "Non-Arabic label or arrow remains: " + control.text)
	best_distance = save_best
	bank = save_bank
	shop = Shop.new()
	shop.load_data(save_shop)
	challenges.load_data(save_challenges)
	_apply_upgrades()
	audio.muted = save_muted
	save_data()
	mode = Mode.MENU
	print("OASIS RUNNER: PASS — %s fair rows, seven obstacle variants, pooled actors=%s, progressive saved challenges, wallet recovery, manual tools, death loss and swipes." % [verified, entities_created])
	audio.shutdown()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()

func _capture() -> void:
	while intro_active: await get_tree().process_frame
	await get_tree().create_timer(2).timeout
	get_viewport().get_texture().get_image().save_png("res://build/menu.png")
	if "--review-portrait" in OS.get_cmdline_user_args():
		ui.show_help()
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png("res://build/portrait-help.png")
		shop.levels.bag = 2
		shop.stock = {"shield": 1, "magnet": 1, "boost": 1}
		start_run()
		countdown = 0
		runner.lane = 2
		await get_tree().create_timer(1.2).timeout
		pause_run()
		ui.overlay.hide()
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/portrait-game.png")
		_clear_entities()
		for item in [["boulder", 0, -8], ["barrels", 2, -22], ["canopy", 1, -38], ["cart", 0, -58]]:
			_add_entity(item[0], item[1], item[2])
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/obstacle-review.png")
		_clear_entities()
		for lane in 3:
			var wall := _add_entity(["barrier", "barrels", "boulder"][lane], lane, -16)
			wall.required_action = "jump"
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/forced-jump-review.png")
		_clear_entities()
		for lane in 3:
			var wall := _add_entity("gate" if lane == 1 else "canopy", lane, -16)
			wall.required_action = "slide"
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/forced-slide-review.png")
		ui.show_pause()
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/portrait-pause.png")
		ui.hide()
		world.camera.position = runner.position + Vector3(3.4, 2.4, 4)
		world.camera.look_at(runner.position + Vector3(0, 1.3, 0))
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/character-review.png")
		runner.slide()
		for i in 18: runner.tick(1.0 / 60, 17, false)
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/slide-review.png")
		runner.jump()
		for i in 20: runner.tick(1.0 / 60, 17, false)
		world.camera.position = runner.position + Vector3(3.5, 4, 6.3)
		world.camera.look_at(runner.position + Vector3(0, 2.6, 0))
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/jump-review.png")
		runner.reset()
		world.set_camera(0, 0, 0)
		ui.show()
		bank = 200000
		ui.show_shop("results")
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/shop-upgrades.png")
		ui.show_shop("results", "tools")
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/shop-tools.png")
		shop.stock = {"shield": 0, "magnet": 0, "boost": 0}
		shop.levels.bag = 0
		ui.show_shop("results", "tools")
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/shop-starter-bag.png")
		ui.show_results(1200, 42, 15, true)
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/ostrich-results.png")
		get_tree().quit()
		return
	await get_tree().create_timer(6).timeout
	print("Preview: %s FPS, %s draw calls, %s rendered objects." % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
