class_name Main
extends Node2D
## Owns the screen state, the chosen chapter, fighter and difficulty, which chapters are
## open, touch ownership, pause, and creating and dropping each Encounter.

enum Screen { FIGHTER, MAP, LAUNCH, PLAYING, VICTORY, LOST, CLEAR }

const NO_FINGER := -1
const LogBook := preload("res://field_log.gd")
const SWEEPER: Fighter = preload("res://fighters/rail_sweeper.tres")
## Hangar order, left to right.
const FIGHTERS: Array[Fighter] = [
	preload("res://fighters/latch.tres"), SWEEPER, preload("res://fighters/viper.tres"),
]
const DIFFICULTIES: Array[Difficulty] = [
	preload("res://difficulties/easy.tres"), preload("res://difficulties/normal.tres"),
	preload("res://difficulties/hard.tres"),
]
const DEFAULT_FIGHTER := 1
const NORMAL := 1
const LAUNCH_TICKS := 120
const VICTORY_TICKS := 420
const DAILY_FINISH_TICKS := 90
const LOST_HOLD_TICKS := 48
## Debug opening practice stops at 0:34 (T18).
const OPENING_END_TICK := 2040

var screen: Screen = Screen.FIGHTER
var fighter_index := DEFAULT_FIGHTER
var gun_mode := 0
var difficulty_index := NORMAL
## The difficulty the current run was launched with. Retry and Replay reuse it.
var run_difficulty: Difficulty = DIFFICULTIES[NORMAL]
## Chapter on the map, and the one being flown. Retry and Replay reuse that one.
var chapter_index := 0
var run_chapter := 0
var progress_store := ProgressStore.new()
var progress: Progress
var session_only := false
var clear_result: Dictionary = {}
var arcade_page: StringName = &""
var arcade_store: ArcadeStore
var records := ArcadeRecords.new()
var arcade_session_only := false
var notes := SessionNotes.new()
var note_index := 0
var color_index := 0
# Failed equips affect this ship only. PB saves still merge the latest durable color.
var _session_color := -1
var active_color: int:
	get:
		var id := _session_color if _session_color >= 0 else records.color
		return id if ArcadeRecords.unlocked(id, progress) else 0
var day_provider: Callable = RunSpec.utc_day
var today: RunSpec
var run_spec: RunSpec
var lap := 1
var prior_ticks := 0
var confirming_end := false
var _eligible := false
var _debug_session := false
## Practice may reveal later maps for this session only. Progress owns earned unlocks.
var chapters_cleared := 0
var encounter: Encounter = null
var paused := false
## Field Log overlay on MAP (0 Route, 1 Craft, 2 Threats, sector 0..3).
var log_open := false
var log_tab := 0
var log_sector := 0
var log_threat: StringName = LogBook.FIRST_THREAT
## Ticks in the current LAUNCH, VICTORY or LOST hold.
var state_ticks := 0
## Animation clock for the hangar bay. Restarts when another craft rolls in.
var preview_ticks := 0
var scroll_ticks := 0

## Debug-only state: opening practice and boss shortcut (T18, step 5).
## Shortcuts and diagnostic output are enabled only in debug builds.
var opening_mode := false
var _debug_fighter := DEFAULT_FIGHTER
var _debug_rank := 1
var _debug_mode := 0
var _debug_difficulty := NORMAL
var _debug_chapter := 0
var _fighter_modes := PackedInt32Array([0, 0, 0])
## One stage per chapter and difficulty for the map and Field Log to read. Runs build
## their own.
var _briefings: Dictionary[Vector2i, LaunchRail] = {}
var _debug_start_opening := false
var _debug_start_boss := false
var _debug_at_boss := false
var _opening_first_drag_logged := false
var _boss_volleys := 0
var _paired_volleys := 0

## One owner for steering or an action that commits on release.
var _finger := NO_FINGER
var _held_action: StringName = &""
var _drag := Vector2.ZERO
var _activity: JavaObject
var _arrows: Dictionary[Key, bool] = {}
# A fast tap may start and finish between two physics ticks.
var _tapped := Vector2.ZERO
var firing := true
var reduced_motion := false

@onready var arena: Node2D = $Arena
@onready var hud: CanvasLayer = $HUD
@onready var sfx: Node = $Sfx


func _ready() -> void:
	if OS.has_feature("web"):
		var page := JavaScriptBridge.get_interface("breakOrbitPage")
		reduced_motion = page != null and page.reducedMotion == true
	var loaded := progress_store.load_progress()
	progress = loaded.progress
	session_only = not loaded.ok
	if arcade_store == null:
		arcade_store = ArcadeStore.memory() if progress_store._memory else ArcadeStore.new()
	_merge_records()
	today = RunSpec.daily(day_provider.call())
	chapters_cleared = progress.chapters_cleared
	chapter_index = mini(chapters_cleared, ChapterCatalog.count() - 1)
	if OS.is_debug_build():
		_apply_debug_args()
	_activity = null
	get_viewport().size_changed.connect(_center_arena)
	_center_arena()
	arena.main = self
	if Engine.has_singleton("AndroidRuntime"):
		_activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if OS.is_debug_build() and _debug_start_boss:
		start_boss_debug()
	elif OS.is_debug_build() and _debug_start_opening:
		start_opening()
	else:
		_enter_fighter()


func hud_active() -> bool:
	return screen == Screen.LAUNCH or screen == Screen.PLAYING or screen == Screen.VICTORY


func _chosen_fighter() -> Fighter:
	return FIGHTERS[fighter_index]


## The gun a craft in the hangar was last given.
func gun_of(index: int) -> int:
	return _fighter_modes[index]


## Tuning the Field Log quotes for the selected chapter and difficulty. Read-only.
func briefing() -> LaunchRail:
	var key := Vector2i(chapter_index, difficulty_index)
	if not _briefings.has(key):
		_briefings[key] = DIFFICULTIES[difficulty_index].build_stage(chapter_index)
	return _briefings[key]


func is_open(chapter: int) -> bool:
	return chapter >= 0 and chapter < ChapterCatalog.count() and chapter <= chapters_cleared


func _debug_fighter_resource() -> Fighter:
	return FIGHTERS[_debug_fighter]


func _refresh_view(sync_menu := true) -> void:
	arena.queue_redraw()
	if hud != null and hud.has_method("refresh"):
		hud.refresh(self, sync_menu)


# ---- state entries (T5) ----------------------------------------------------

func _leave_run() -> void:
	run_spec = null
	lap = 1
	prior_ticks = 0
	_eligible = false
	opening_mode = false
	_debug_at_boss = false
	clear_result = {}
	confirming_end = false
	arcade_page = &""
	encounter = null
	arena.encounter = null
	if screen not in [Screen.FIGHTER, Screen.MAP]:
		sfx.stop_all()
		sfx.set_paused(false)
	paused = false
	state_ticks = 0
	_forget_touch()


func _enter_fighter(page: StringName = &"") -> void:
	_leave_run()
	screen = Screen.FIGHTER
	arena.enter_screen()
	_reset_log()
	_show_page(page)


func _enter_map() -> void:
	_leave_run()
	screen = Screen.MAP
	arena.enter_screen()
	_prepare_map()
	_refresh_view()


func _choose() -> void:
	if screen == Screen.FIGHTER and arcade_page == &"":
		_enter_map()


func _select_fighter(index: int) -> void:
	if screen != Screen.FIGHTER or arcade_page != &"":
		return
	var step := index - fighter_index
	fighter_index = posmod(index, FIGHTERS.size())
	gun_mode = _fighter_modes[fighter_index]
	preview_ticks = 0
	arena.turn_hangar(step)
	hud.menu.turn(signi(step))
	sfx.play(&"button")
	_refresh_view()


func _select_mode(mode: int) -> void:
	if screen != Screen.FIGHTER or arcade_page != &"" or mode == gun_mode:
		return
	gun_mode = clampi(mode, 0, 1)
	_fighter_modes[fighter_index] = gun_mode
	arena.swap_gun()
	sfx.play(&"button")
	_refresh_view()


func _select_difficulty(index: int) -> void:
	if screen != Screen.FIGHTER or arcade_page != &"" or index == difficulty_index:
		return
	difficulty_index = clampi(index, 0, DIFFICULTIES.size() - 1)
	sfx.play(&"button")
	_refresh_view()


## Locked chapters can be looked at but not flown.
func _select_chapter(index: int) -> void:
	index = clampi(index, 0, ChapterCatalog.count() - 1)
	if screen != Screen.MAP or log_open or index == chapter_index:
		return
	hud.menu.turn(signi(index - chapter_index))
	chapter_index = index
	_prepare_map()
	sfx.play(&"button")
	_refresh_view()


func _prepare_map() -> void:
	# Locked previews and log portraits can draw before the first flight.
	var view := ChapterCatalog.presentation(chapter_index)
	if view != null:
		view.warm()
	_reset_log()


func _launch() -> void:
	if screen != Screen.MAP or log_open or not is_open(chapter_index):
		return
	var rank: int = _debug_rank if OS.is_debug_build() else 1
	var spec := RunSpec.campaign(chapter_index, fighter_index, gun_mode, difficulty_index)
	_begin_attempt(spec, true, rank == 1 and not _debug_session and progress.is_open(chapter_index), rank)


func _challenge() -> bool:
	return run_spec != null and run_spec.mode != &"campaign"


## Daily shows the drive breaking, then goes straight to the time card.
func victory_ticks() -> int:
	return DAILY_FINISH_TICKS if _challenge() else VICTORY_TICKS


func _begin_attempt(spec: RunSpec, launch: bool, eligible: bool, rank := 1) -> void:
	run_spec = spec
	run_chapter = spec.chapter
	lap = 1
	prior_ticks = 0
	_debug_at_boss = false
	if eligible and notes.enabled:
		notes.begin(spec.mode, spec.chapter, spec.fighter_index, spec.gun, spec.level)
	_start_lap(launch, rank, eligible)


func _start_lap(launch: bool, rank: int, eligible: bool, hull := -1) -> void:
	run_difficulty = DIFFICULTIES[run_spec.level_for(lap)]
	_start_run(FIGHTERS[run_spec.fighter_index], run_spec.build_stage(lap), rank, launch,
		false, run_spec.gun, eligible, hull)


## Debug shortcuts and test fixtures can supply a custom encounter without an attempt.
func _start_run(fighter: Fighter, stage: LaunchRail, rank: int, from_launch: bool, keep_opening: bool,
		mode: int = -1, eligible := false, hull := -1) -> void:
	_eligible = eligible
	arcade_page = &""
	confirming_end = false
	clear_result = {}
	opening_mode = keep_opening
	_opening_first_drag_logged = false
	_boss_volleys = 0
	_paired_volleys = 0
	_reset_log()
	var chosen_mode: int = gun_mode if mode < 0 else clampi(mode, 0, 1)
	LogBook.Sprites.warm(stage.chapter)
	firing = true
	encounter = Encounter.new(stage, fighter, chosen_mode)
	encounter.rank = rank
	if hull > 0:
		encounter.hull = hull
	arena.encounter = encounter
	paused = false
	state_ticks = 0
	_forget_touch()
	sfx.start_run()
	screen = Screen.LAUNCH if from_launch else Screen.PLAYING
	arena.enter_screen()
	_refresh_view()


func _enter_victory() -> void:
	if paused or screen not in [Screen.PLAYING, Screen.LAUNCH]:
		return
	if _challenge():
		if screen != Screen.PLAYING or encounter.outcome != Encounter.Outcome.WON \
				or encounter.ticks <= 0 or encounter.hull < 0 or encounter.hull > encounter.max_hull:
			return
		if run_spec.mode == &"endless":
			if encounter.hull <= 0:
				_enter_lost()
			else:
				prior_ticks += encounter.ticks
				lap += 1
				_start_lap(true, 1, _eligible, encounter.hull)
			return
	sfx.stop_music()
	screen = Screen.VICTORY
	state_ticks = 0
	paused = false
	_forget_touch()
	arena.reset_effects()
	_refresh_view()


func _enter_lost() -> void:
	if paused or screen not in [Screen.PLAYING, Screen.LAUNCH]:
		return
	var lethal_win := _challenge() and run_spec.mode == &"endless" and encounter.outcome == Encounter.Outcome.WON
	var lost := encounter.outcome == Encounter.Outcome.LOST or lethal_win
	if _challenge() and (screen != Screen.PLAYING or not lost or encounter.hull != 0 or encounter.ticks <= 0):
		return
	if _challenge():
		_challenge_result(false, lethal_win)
	if lost and _eligible:
		notes.finish(&"lost", encounter, lap, prior_ticks)
	sfx.stop_music()
	screen = Screen.LOST
	state_ticks = 0
	paused = false
	_forget_touch()
	_refresh_view()


func _merge_records() -> void:
	var latest := arcade_store.load_records()
	records.merge(latest.records, latest.ok)
	arcade_session_only = arcade_session_only or not latest.ok


func _save_records(equipping := false) -> void:
	var saved := arcade_store.save_records(records, equipping)
	records = saved.records
	if equipping:
		_session_color = -1 if saved.ok else records.color
	arcade_session_only = not saved.ok or _session_color >= 0


func _challenge_result(won: bool, lethal_win := false) -> void:
	var completed := lap if lethal_win else lap - 1
	var step := 0 if lethal_win else RunSpec.distance_step(encounter)
	var valid := _eligible and encounter.ticks > 0 and encounter.ticks <= Progress.MAX_TICKS
	clear_result = {"accepted": valid, "laps": completed, "step": step, "new_best": false}
	if not valid or (run_spec.mode == &"daily" and not won):
		return
	_merge_records()
	if won:
		clear_result.new_best = records.record_daily(run_spec.day, encounter.ticks)
		if records.daily_best(run_spec.day) == 0:
			# A rollback outside the seven retained dates cannot be saved.
			arcade_session_only = true
	else:
		clear_result.new_best = records.record_endless(completed, step)
	if clear_result.new_best:
		_save_records()


func _enter_clear() -> void:
	if paused or screen not in [Screen.VICTORY, Screen.PLAYING, Screen.LAUNCH]:
		return
	var finished := screen == Screen.VICTORY and state_ticks >= victory_ticks()
	if _challenge():
		if not finished or run_spec.mode != &"daily" or encounter.outcome != Encounter.Outcome.WON:
			return
		_challenge_result(true)
	else:
		_campaign_result(_eligible and finished)
	if clear_result.accepted:
		notes.finish(&"clear", encounter)
	screen = Screen.CLEAR
	state_ticks = 0
	arena.enter_clear()
	_forget_touch()
	_refresh_view()


func _merge_progress() -> void:
	var latest := progress_store.load_progress()
	progress.merge(latest.progress)
	session_only = session_only or not latest.ok
	chapters_cleared = maxi(chapters_cleared, progress.chapters_cleared)


func _campaign_result(eligible: bool) -> void:
	if eligible:
		_merge_progress()
	var grade := ArcadeRecords.grade(progress.record_for(run_chapter, run_difficulty.level))
	var previous := progress.chapters_cleared
	clear_result = progress.record_clear(run_chapter, run_difficulty.level, encounter, eligible)
	clear_result.first_clear = progress.chapters_cleared > previous
	clear_result.grade_up = grade != ArcadeRecords.grade(progress.record_for(run_chapter, run_difficulty.level))
	clear_result.new_color = -1
	if clear_result.first_clear:
		clear_result.new_color = ArcadeRecords.REQUIRED_CHAPTERS.find(progress.chapters_cleared)
	if clear_result.accepted and (clear_result.new_best or clear_result.new_medals != 0):
		var saved := progress_store.save_progress(progress)
		session_only = not saved.ok
	chapters_cleared = maxi(chapters_cleared, progress.chapters_cleared)
	if OS.is_debug_build() and not clear_result.accepted:
		# Keep the shortcut usable without ever mutating the player's records.
		chapters_cleared = maxi(chapters_cleared, run_chapter + 1)
	var destination := ChapterCatalog.presentation(run_chapter + 1)
	if destination != null:
		destination.warm()


func _retry() -> void:
	if screen != Screen.LOST or state_ticks < LOST_HOLD_TICKS:
		return
	_restart(&"retry")


func _replay() -> void:
	if screen == Screen.CLEAR:
		_restart(&"replay")


func _restart(action: StringName) -> void:
	if run_spec != null:
		if _eligible:
			notes.followup(action)
		_begin_attempt(run_spec, false, _eligible)
		return
	if opening_mode and OS.is_debug_build():
		print("[opening] tick=%d retry fighter=%s" % [encounter.ticks, encounter.fighter.id])
	_debug_at_boss = false
	_start_run(encounter.fighter, run_difficulty.build_stage(run_chapter), 1, false, opening_mode, encounter.gun_mode)


func _next_chapter() -> void:
	if screen != Screen.CLEAR or _challenge() or not is_open(run_chapter + 1):
		return
	if _eligible:
		notes.followup(&"next")
	chapter_index = run_chapter + 1
	_enter_map()
	sfx.play(&"button")


# ---- tick ------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _is_covered():
		_forget_touch()
		_pause()
	if paused:
		return
	advance_tick()


## Advances the non-paused game by one 1/60 s tick. Tests call it directly.
func advance_tick() -> void:
	var previous := screen
	var reveal := screen == Screen.LOST and state_ticks == LOST_HOLD_TICKS - 1
	if not reduced_motion or hud_active():
		scroll_ticks += 1
	match screen:
		Screen.FIGHTER:
			if not reduced_motion:
				preview_ticks += 1
		Screen.LAUNCH:
			state_ticks += 1
			if state_ticks >= LAUNCH_TICKS:
				screen = Screen.PLAYING
				state_ticks = 0
				_drag = Vector2.ZERO
		Screen.PLAYING:
			_advance_playing()
		Screen.VICTORY:
			state_ticks += 1
			if state_ticks >= victory_ticks():
				_enter_clear()
				return
		Screen.LOST:
			if state_ticks < LOST_HOLD_TICKS:
				state_ticks += 1
		_:
			pass
	arena.advance_motion()
	hud.advance_motion()
	# Menu choices refresh on input and resize. Only a transition or the
	# end of the loss hold can change the menu during an ordinary tick.
	_refresh_view(screen != previous or reveal)


func _advance_playing() -> void:
	arena.advance_effects()
	var drag_now := _drag
	_drag = Vector2.ZERO
	if _finger == NO_FINGER and (not _arrows.is_empty() or _tapped != Vector2.ZERO):
		var direction := _arrow_direction() if not _arrows.is_empty() else _tapped
		drag_now = direction.normalized() * encounter.speed_limit()
	_tapped = Vector2.ZERO
	encounter.step(drag_now, firing)
	_consume_events()
	if opening_mode and OS.is_debug_build() and not _opening_first_drag_logged and drag_now.length_squared() > 0.0:
		_opening_first_drag_logged = true
		print("[opening] tick=%d first_drag x=%.1f y=%.1f" % [encounter.ticks, drag_now.x, drag_now.y])
	if encounter.outcome == Encounter.Outcome.WON:
		_enter_victory()
	elif encounter.outcome == Encounter.Outcome.LOST:
		_enter_lost()
	elif opening_mode and encounter.ticks >= OPENING_END_TICK:
		if OS.is_debug_build():
			print("[opening] tick=%d stopped" % encounter.ticks)
		_enter_lost()


func _consume_events() -> void:
	if OS.is_debug_build():
		if opening_mode:
			_log_opening_events(encounter.events)
		if encounter.fighter == SWEEPER and encounter.phase >= Encounter.Phase.CLAMPS:
			_count_sweeper_hits()
	arena.consume(encounter.events, encounter)
	sfx.play_events(encounter.events)


## Forward shots of a volley reach a boss part together. Count the left and
## right banks once each, including when rank 3 fires two shots per bank.
func _count_sweeper_hits() -> void:
	var banks: Dictionary[int, int] = {}
	for event in encounter.events:
		if event.type != &"shot_hit" or event.diagonal or event.target == &"enemy":
			continue
		var side := 1 if event.offset_x < 0.0 else 2
		banks[event.volley] = int(banks.get(event.volley, 0)) | side
	_boss_volleys += banks.size()
	for mask in banks.values():
		if mask == 3:
			_paired_volleys += 1
	if encounter.outcome != Encounter.Outcome.RUNNING:
		print("[sweeper] tick=%d boss_volleys=%d both_banks=%d" % [
			encounter.ticks, _boss_volleys, _paired_volleys])


func _log_opening_events(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		match event.get("type", &""):
			&"sentry_flash":
				print("[opening] tick=%d sentry_flash enemy=%d" % [encounter.ticks, int(event.enemy_id)])
			&"hull_hit":
				print("[opening] tick=%d hull_hit hull=%d cause=%s" % [encounter.ticks, int(event.hull), event.cause])
			&"enemy_destroyed":
				print("[opening] tick=%d enemy_destroyed kind=%s" % [encounter.ticks, event.kind])
			&"cell_collected":
				print("[opening] tick=%d cell_collected rank=%d" % [encounter.ticks, int(event.rank)])
			_:
				pass


# ---- input and lifecycle (T8, T5) -----------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_key_input(event)
	elif event is InputEventScreenTouch:
		if event.pressed:
			if event.double_tap and (paused or arcade_page != &""):
				return
			_touch_down(event.index, event.position)
		elif event.index == _finger:
			var action := _held_action
			_forget_touch()
			if event.canceled or action == &"" or _is_covered():
				return
			if action == &"resume":
				if paused and not confirming_end and hud.resume_rect().has_point(event.position):
					_pause_action(&"resume")
				else:
					_refresh_view()
			elif hud.button_at(event.position) == action:
				if paused:
					_pause_action(action)
				elif screen == Screen.FIGHTER:
					_fighter_action(action)
				else:
					_result_action(action)
	elif event is InputEventScreenDrag and event.index == _finger and not paused and screen == Screen.PLAYING:
		_drag += event.relative


func _arrow_direction() -> Vector2:
	return Vector2(int(_arrows.has(KEY_RIGHT)) - int(_arrows.has(KEY_LEFT)),
		int(_arrows.has(KEY_DOWN)) - int(_arrows.has(KEY_UP)))


func _key_input(event: InputEventKey) -> void:
	var key := event.keycode
	if not event.pressed:
		_arrows.erase(key)
		return
	if event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or _is_covered():
		return
	if OS.is_debug_build() and key >= KEY_F1 and key <= KEY_F6:
		_debug_key(key)
		return
	var arrow := key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	if not arrow and key not in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_P]:
		return
	if hud_active() and not paused:
		if key in [KEY_ESCAPE, KEY_P]:
			hud.navigation.use_keyboard()
			_pause()
		elif screen in [Screen.LAUNCH, Screen.PLAYING]:
			if arrow and _finger == NO_FINGER:
				_arrows[key] = true
				if screen == Screen.PLAYING:
					_tapped = _arrow_direction()
			elif key == KEY_SPACE:
				firing = not firing
				_refresh_view()
		return
	if _finger != NO_FINGER or (screen == Screen.LOST and state_ticks < LOST_HOLD_TICKS):
		return
	if key == KEY_P and not paused:
		return
	hud.navigation.use_keyboard()
	if key in [KEY_ESCAPE, KEY_P]:
		if paused:
			_pause_action(&"cancel" if confirming_end else &"resume")
		elif screen != Screen.FIGHTER or arcade_page != &"":
			_back_pressed()
	elif arrow:
		hud.navigation.move(key)
	else:
		var action: StringName = hud.navigation.current
		if paused:
			_pause_action(action)
		elif screen == Screen.FIGHTER:
			_fighter_action(action)
		elif screen == Screen.MAP:
			_map_action(action)
		else:
			_result_action(action)


func _notification(what: int) -> void:
	match what:
		# A browser reports only the window's focus (T28).
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_forget_touch()
			_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back_pressed()


func _back_pressed() -> void:
	_forget_touch()
	if paused:
		_pause_action(&"cancel" if confirming_end else &"end_run")
		return
	match screen:
		Screen.FIGHTER:
			if arcade_page != &"":
				_arcade_action(&"back")
			else:
				get_tree().quit()
		Screen.MAP:
			if log_open:
				_close_log()
			else:
				sfx.play(&"button")
				_enter_fighter()
		Screen.LOST, Screen.CLEAR:
			_return_to_origin()
		Screen.LAUNCH, Screen.PLAYING, Screen.VICTORY:
			_pause()


func _reset_log() -> void:
	log_open = false
	log_tab = 0
	log_sector = 0
	log_threat = LogBook.roster(chapter_index).keys()[0]


func _open_log(tab: int, sector: int) -> void:
	if not LogBook.roster(chapter_index).has(log_threat):
		log_threat = LogBook.roster(chapter_index).keys()[0]
	log_open = true
	log_tab = clampi(tab, 0, 2)
	log_sector = clampi(sector, 0, 3)
	sfx.play(&"button")
	_refresh_view()


func _close_log() -> void:
	_reset_log()
	sfx.play(&"button")
	_refresh_view()


# ---- Arcade pages ----------------------------------------------------------

func _show_page(page: StringName) -> void:
	_forget_touch()
	arcade_page = page
	match page:
		&"hub", &"daily", &"endless", &"colors":
			_merge_records()
			if page in [&"hub", &"daily"]:
				today = RunSpec.daily(day_provider.call())
			if page == &"colors":
				_merge_progress()
				color_index = active_color
		&"notes":
			note_index = maxi(0, notes.rows.size() - 1)
	_refresh_view()


func _arcade_action(action: StringName) -> void:
	if screen != Screen.FIGHTER or arcade_page == &"":
		return
	if action == &"back":
		match arcade_page:
			&"hub", &"guide":
				_show_page(&"")
			&"notes", &"erase":
				_show_page(&"playtest")
			_:
				_show_page(&"hub")
		return
	match arcade_page:
		&"guide":
			if action == &"motion":
				reduced_motion = not reduced_motion
				preview_ticks = 0
				arena.enter_screen()
				_refresh_view()
		&"hub":
			if action in [&"daily", &"endless", &"colors", &"playtest"]:
				_show_page(action)
		&"daily", &"endless":
			if action == &"start_run":
				var spec := today if arcade_page == &"daily" else RunSpec.endless(fighter_index, gun_mode)
				_begin_attempt(spec, true, not _debug_session and _debug_rank == 1)
		&"colors":
			if action in [&"color_0", &"color_1", &"color_2"]:
				color_index = int(String(action).right(1))
			elif action == &"equip" and not _debug_session:
				_merge_progress()
				_merge_records()
				if color_index != active_color and records.equip(color_index, progress):
					_save_records(true)
			_refresh_view()
		&"playtest":
			match action:
				&"toggle_notes":
					if notes.enabled:
						notes.stop()
					else:
						notes.start()
					_refresh_view()
				&"view_notes":
					_show_page(&"notes")
				&"erase_notes":
					_show_page(&"erase")
		&"notes":
			if action == &"older" and note_index > 0:
				note_index -= 1
			elif action == &"newer" and note_index + 1 < notes.rows.size():
				note_index += 1
			_refresh_view()
		&"erase":
			if action in [&"confirm_erase", &"cancel"]:
				if action == &"confirm_erase":
					notes.clear()
					note_index = 0
				_show_page(&"playtest")


func _fighter_action(action: StringName) -> void:
	if screen != Screen.FIGHTER:
		return
	if arcade_page != &"":
		_arcade_action(action)
		return
	hud.menu.press(action)
	match action:
		&"guide":
			_show_page(&"guide")
		&"arcade":
			_show_page(&"hub")
		&"prev":
			_select_fighter(fighter_index - 1)
		&"next":
			_select_fighter(fighter_index + 1)
		&"mode_0":
			_select_mode(0)
		&"mode_1":
			_select_mode(1)
		&"easy":
			_select_difficulty(0)
		&"normal":
			_select_difficulty(1)
		&"hard":
			_select_difficulty(2)
		&"choose":
			sfx.play(&"button")
			_choose()


## Map actions and the Field Log overlay (T23). While the log is open, only
## tab, roster and close actions apply. All other map actions are ignored so taps
## cannot reach Launch or Back behind the overlay.
func _map_action(action: StringName) -> void:
	if screen != Screen.MAP or action == &"":
		return
	hud.menu.press(action)
	if log_open:
		match action:
			&"route":
				log_tab = 0
				sfx.play(&"button")
				_refresh_view()
			&"craft":
				log_tab = 1
				sfx.play(&"button")
				_refresh_view()
			&"threats":
				log_tab = 2
				sfx.play(&"button")
				_refresh_view()
			&"close":
				_close_log()
			_:
				if log_tab == 2 and LogBook.roster(chapter_index).has(action) and action != log_threat:
					log_threat = action
					sfx.play(&"button")
					_refresh_view()
		return
	match action:
		&"launch":
			if is_open(chapter_index):
				sfx.play(&"button")
				_launch()
		&"back":
			sfx.play(&"button")
			_enter_fighter()
		&"chapter_prev":
			_select_chapter(chapter_index - 1)
		&"chapter_next":
			_select_chapter(chapter_index + 1)
		&"log":
			_open_log(0, 0)
		&"sector_0", &"sector_1", &"sector_2", &"sector_3":
			var text: String = String(action)
			_open_log(0, int(text.substr(text.length() - 1)))
		_:
			pass


## Android reports lost focus to Godot only when the whole app pauses. The
## notification shade and system dialogs take focus without that.
func _is_covered() -> bool:
	return _activity != null and not _activity.hasWindowFocus()


## Buttons act on the first touch here by position: Godot's own buttons follow
## only the first finger, and that finger is usually steering.
func _touch_down(index: int, at: Vector2) -> void:
	hud.navigation.use_pointer()
	if paused:
		if _finger == NO_FINGER:
			if not confirming_end and hud.resume_rect().has_point(at):
				_hold(index, &"resume")
				_refresh_view()
			else:
				_hold(index, hud.button_at(at))
		return
	match screen:
		Screen.FIGHTER:
			if _finger != NO_FINGER:
				return
			var action: StringName = hud.button_at(at)
			if arcade_page != &"" or action in [&"arcade", &"guide"]:
				_hold(index, action)
			else:
				_fighter_action(action)
		Screen.MAP:
			_map_action(hud.button_at(at))
		Screen.LAUNCH, Screen.PLAYING:
			if hud.pause_rect().has_point(at):
				_pause()
			elif _finger == NO_FINGER:
				_finger = index
				if not firing:
					firing = true
					_refresh_view()
		Screen.VICTORY:
			if hud.pause_rect().has_point(at):
				_pause()
		Screen.LOST, Screen.CLEAR:
			if screen == Screen.LOST and state_ticks < LOST_HOLD_TICKS:
				return
			var action: StringName = hud.button_at(at)
			if _challenge():
				_hold(index, action)
			else:
				_result_action(action)


func _hold(index: int, action: StringName) -> void:
	if _finger == NO_FINGER and action != &"":
		_finger = index
		_held_action = action


func _result_action(action: StringName) -> void:
	if screen not in [Screen.LOST, Screen.CLEAR] or (screen == Screen.LOST and state_ticks < LOST_HOLD_TICKS):
		return
	match action:
		&"retry":
			_retry()
		&"replay":
			_replay()
		&"next":
			_next_chapter()
		&"map", &"arcade":
			if _challenge() == (action == &"arcade"):
				_return_to_origin()


func _return_to_origin() -> void:
	if not (paused and confirming_end) and screen not in [Screen.LOST, Screen.CLEAR]:
		return
	var challenge := _challenge()
	if _eligible:
		if paused:
			notes.finish(&"quit", encounter, lap, prior_ticks)
		else:
			notes.followup(&"arcade" if challenge else &"map")
	if challenge:
		_enter_fighter(&"hub")
	else:
		_enter_map()
	sfx.play(&"button")


func _pause_action(action: StringName) -> void:
	if not paused:
		return
	if not confirming_end and action == &"resume":
		_forget_touch()
		sfx.set_paused(false)
		paused = false
		_refresh_view()
		return
	if confirming_end and action == &"confirm_end":
		_return_to_origin()
		return
	if (confirming_end and action == &"cancel") or (not confirming_end and action == &"end_run"):
		_forget_touch()
		confirming_end = not confirming_end
		_refresh_view()


func _pause() -> void:
	if paused or not hud_active():
		return
	paused = true
	_forget_touch()
	sfx.set_paused(true)
	_refresh_view()


func _forget_touch() -> void:
	_arrows.clear()
	_tapped = Vector2.ZERO
	_finger = NO_FINGER
	_held_action = &""
	_drag = Vector2.ZERO


func _center_arena() -> void:
	var origin := ((get_viewport_rect().size - Encounter.ARENA) / 2.0).floor()
	arena.position = origin


# ---- debug-only shortcuts (absent from release builds) ---------------------

func _apply_debug_args() -> void:
	if not OS.is_debug_build():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fighter="):
			var craft := ["latch", "sweeper", "viper"].find(arg.get_slice("=", 1))
			_debug_fighter = craft if craft >= 0 else DEFAULT_FIGHTER
		elif arg.begins_with("--rank="):
			_debug_session = true
			_debug_rank = clampi(int(arg.get_slice("=", 1)), 1, 3)
		elif arg.begins_with("--mode="):
			var value: String = arg.get_slice("=", 1)
			_debug_mode = 1 if value in ["alt", "1", "slug", "rapid", "spread"] else 0
		elif arg.begins_with("--difficulty="):
			var level := ["easy", "normal", "hard"].find(arg.get_slice("=", 1))
			_debug_difficulty = level if level >= 0 else NORMAL
		elif arg.begins_with("--chapter="):
			# Opens the map there, as if the chapters before it were cleared.
			_debug_chapter = clampi(int(arg.get_slice("=", 1)), 1, ChapterCatalog.count()) - 1
			_debug_session = true
			chapters_cleared = maxi(chapters_cleared, _debug_chapter)
			chapter_index = _debug_chapter
		elif arg == "--opening":
			_debug_start_opening = true
		elif arg == "--boss":
			_debug_start_boss = true


func _interrupt_for_debug() -> void:
	# Drop any pending observation without counting an artificial quit.
	if notes.enabled:
		notes.stop()
		notes.start()
	_leave_run()


## Debug opening practice (T18): W1 at 0:00 with the debug fighter at rank 1.
## Stops at tick 2040, holds as long as LOST, then offers Retry only.
func start_opening() -> void:
	if not OS.is_debug_build():
		return
	_interrupt_for_debug()
	print("[opening] start fighter=%s" % _debug_fighter_resource().id)
	run_difficulty = DIFFICULTIES[_debug_difficulty]
	run_chapter = 0
	_start_run(_debug_fighter_resource(), run_difficulty.build_stage(), 1, false, true, _debug_mode)


## Debug shortcut: start directly at the debug chapter's boss.
func start_boss_debug() -> void:
	if not OS.is_debug_build():
		return
	_interrupt_for_debug()
	_debug_at_boss = true
	run_difficulty = DIFFICULTIES[_debug_difficulty]
	run_chapter = _debug_chapter
	var boss_stage := run_difficulty.build_stage(run_chapter)
	boss_stage.spawns = []
	boss_stage.calm_tick = 0
	boss_stage.clamps_tick = 0
	boss_stage.calm_preview_offsets = PackedInt32Array()
	_start_run(_debug_fighter_resource(), boss_stage, _debug_rank, false, false, _debug_mode)


func _debug_key(keycode: int) -> void:
	if not OS.is_debug_build():
		return
	match keycode:
		KEY_F1:
			_debug_fighter = (_debug_fighter + 1) % FIGHTERS.size()
			if _debug_at_boss:
				start_boss_debug()
			elif opening_mode:
				start_opening()
		KEY_F2:
			_debug_rank = 1 + (_debug_rank % 3)
			if _debug_at_boss:
				start_boss_debug()
		KEY_F3:
			start_boss_debug()
		KEY_F4:
			start_opening()
		KEY_F5:
			_debug_difficulty = (_debug_difficulty + 1) % DIFFICULTIES.size()
			if _debug_at_boss:
				start_boss_debug()
			elif opening_mode:
				start_opening()
		KEY_F6:
			_debug_chapter = (_debug_chapter + 1) % ChapterCatalog.count()
			if _debug_at_boss:
				start_boss_debug()
		_:
			pass
