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

## The finger that steers. While paused, the finger holding Resume.
var _finger := NO_FINGER
var _drag := Vector2.ZERO
var _activity: JavaObject

@onready var arena: Node2D = $Arena
@onready var hud: CanvasLayer = $HUD
@onready var sfx: Node = $Sfx


func _ready() -> void:
	var loaded := progress_store.load_progress()
	progress = loaded.progress
	session_only = not loaded.ok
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


func _refresh_view() -> void:
	arena.queue_redraw()
	if hud != null and hud.has_method("refresh"):
		hud.refresh(self)


# ---- state entries (T5) ----------------------------------------------------

func _enter_fighter() -> void:
	screen = Screen.FIGHTER
	encounter = null
	arena.encounter = null
	arena.enter_screen()
	_reset_log()
	paused = false
	state_ticks = 0
	_forget_touch()
	_refresh_view()


func _enter_map() -> void:
	screen = Screen.MAP
	encounter = null
	arena.encounter = null
	arena.enter_screen()
	_prepare_map()
	paused = false
	state_ticks = 0
	_forget_touch()
	_refresh_view()


func _choose() -> void:
	if screen == Screen.FIGHTER:
		_enter_map()


func _select_fighter(index: int) -> void:
	if screen != Screen.FIGHTER:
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
	if screen != Screen.FIGHTER or mode == gun_mode:
		return
	gun_mode = clampi(mode, 0, 1)
	_fighter_modes[fighter_index] = gun_mode
	arena.swap_gun()
	sfx.play(&"button")
	_refresh_view()


func _select_difficulty(index: int) -> void:
	if screen != Screen.FIGHTER or index == difficulty_index:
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
	run_difficulty = DIFFICULTIES[difficulty_index]
	run_chapter = chapter_index
	var eligible := rank == 1 and not _debug_session and progress.is_open(run_chapter)
	_start_run(_chosen_fighter(), run_difficulty.build_stage(run_chapter), rank, true, false, gun_mode, eligible)


## Creates a fresh encounter and drops the previous one. from_launch starts in
## LAUNCH with the clock at 0:00; otherwise PLAYING starts W1 immediately.
func _start_run(fighter: Fighter, stage: LaunchRail, rank: int, from_launch: bool, keep_opening: bool,
		mode: int = -1, eligible := false) -> void:
	_eligible = eligible
	clear_result = {}
	opening_mode = keep_opening
	_opening_first_drag_logged = false
	_boss_volleys = 0
	_paired_volleys = 0
	_reset_log()
	var chosen_mode: int = gun_mode if mode < 0 else clampi(mode, 0, 1)
	LogBook.Sprites.warm(stage.chapter)
	encounter = Encounter.new(stage, fighter, chosen_mode)
	encounter.rank = rank
	arena.encounter = encounter
	paused = false
	state_ticks = 0
	_forget_touch()
	sfx.start_run()
	screen = Screen.LAUNCH if from_launch else Screen.PLAYING
	arena.enter_screen()
	_refresh_view()


func _enter_victory() -> void:
	sfx.stop_music()
	screen = Screen.VICTORY
	state_ticks = 0
	paused = false
	_forget_touch()
	arena.reset_effects()
	_refresh_view()


func _enter_lost() -> void:
	sfx.stop_music()
	screen = Screen.LOST
	state_ticks = 0
	paused = false
	_forget_touch()
	_refresh_view()


func _enter_clear() -> void:
	if screen == Screen.CLEAR:
		return
	var eligible := _eligible and screen == Screen.VICTORY and state_ticks >= VICTORY_TICKS
	if eligible:
		# Another tab may have finished during this flight. Compare against it
		# before announcing awards, even when this run won't need a write.
		var latest := progress_store.load_progress()
		progress.merge(latest.progress)
		session_only = session_only or not latest.ok
	var previous := progress.chapters_cleared
	clear_result = progress.record_clear(run_chapter, run_difficulty.level, encounter, eligible)
	clear_result.first_clear = progress.chapters_cleared > previous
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
	screen = Screen.CLEAR
	state_ticks = 0
	paused = false
	arena.enter_clear()
	_forget_touch()
	_refresh_view()


func _retry() -> void:
	if screen != Screen.LOST or state_ticks < LOST_HOLD_TICKS:
		return
	var chosen: Encounter = encounter
	if opening_mode and OS.is_debug_build():
		print("[opening] tick=%d retry fighter=%s" % [chosen.ticks, chosen.fighter.id])
	_debug_at_boss = false
	_start_run(chosen.fighter, run_difficulty.build_stage(run_chapter), 1, false, opening_mode, chosen.gun_mode, _eligible)


func _replay() -> void:
	if screen != Screen.CLEAR:
		return
	_debug_at_boss = false
	_start_run(encounter.fighter, run_difficulty.build_stage(run_chapter), 1, false, false, encounter.gun_mode, _eligible)


## From a clear to the map of the chapter it opened.
func _next_chapter() -> void:
	if screen != Screen.CLEAR or not is_open(run_chapter + 1):
		return
	chapter_index = run_chapter + 1
	_enter_map()


# ---- tick ------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _is_covered():
		_pause()
	if paused:
		return
	advance_tick()


## Advances the non-paused game by one 1/60 s tick. Tests call it directly.
func advance_tick() -> void:
	scroll_ticks += 1
	match screen:
		Screen.FIGHTER:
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
			if state_ticks >= VICTORY_TICKS:
				_enter_clear()
				return
		Screen.LOST:
			if state_ticks < LOST_HOLD_TICKS:
				state_ticks += 1
		_:
			pass
	arena.advance_motion()
	hud.advance_motion()
	_refresh_view()


func _advance_playing() -> void:
	arena.advance_effects()
	var drag_now := _drag
	_drag = Vector2.ZERO
	encounter.step(drag_now)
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
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		_debug_key(event.keycode)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		elif event.index == _finger:
			var resume: bool = paused and not event.canceled and hud.resume_rect().has_point(event.position)
			_forget_touch()
			if resume:
				sfx.set_paused(false)
				paused = false
				_refresh_view()
	elif event is InputEventScreenDrag and event.index == _finger and not paused and screen == Screen.PLAYING:
		_drag += event.relative


func _notification(what: int) -> void:
	match what:
		# A browser reports only the window's focus (T28).
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back_pressed()


## Back: quits when paused or on the fighter screen; MAP goes to FIGHTER or
## closes the Field Log when open; the results go to MAP; the pausable states
## pause.
func _back_pressed() -> void:
	if paused:
		get_tree().quit()
		return
	match screen:
		Screen.FIGHTER:
			get_tree().quit()
		Screen.MAP:
			if log_open:
				_close_log()
			else:
				sfx.play(&"button")
				_enter_fighter()
		Screen.LOST, Screen.CLEAR:
			sfx.play(&"button")
			_enter_map()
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


func _fighter_action(action: StringName) -> void:
	if screen != Screen.FIGHTER:
		return
	hud.menu.press(action)
	match action:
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
	if paused:
		if _finger == NO_FINGER and hud.resume_rect().has_point(at):
			_finger = index
			_refresh_view()
		return
	match screen:
		Screen.FIGHTER:
			_fighter_action(hud.button_at(at))
		Screen.MAP:
			_map_action(hud.button_at(at))
		Screen.LAUNCH:
			if hud.pause_rect().has_point(at):
				_pause()
			elif _finger == NO_FINGER:
				_finger = index
		Screen.PLAYING:
			if hud.pause_rect().has_point(at):
				_pause()
			elif _finger == NO_FINGER:
				_finger = index
		Screen.VICTORY:
			if hud.pause_rect().has_point(at):
				_pause()
		Screen.LOST:
			if state_ticks >= LOST_HOLD_TICKS:
				var action: StringName = hud.button_at(at)
				if action == &"retry":
					sfx.play(&"button")
					_retry()
				elif action == &"map":
					sfx.play(&"button")
					_enter_map()
		Screen.CLEAR:
			var action: StringName = hud.button_at(at)
			if action == &"replay":
				sfx.play(&"button")
				_replay()
			elif action == &"next":
				sfx.play(&"button")
				_next_chapter()
			elif action == &"map":
				sfx.play(&"button")
				_enter_map()


func _pause() -> void:
	if paused or not hud_active():
		return
	paused = true
	_forget_touch()
	sfx.set_paused(true)
	_refresh_view()


func _forget_touch() -> void:
	_finger = NO_FINGER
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


## Debug opening practice (T18): W1 at 0:00 with the debug fighter at rank 1.
## Stops at tick 2040, holds as long as LOST, then offers Retry only.
func start_opening() -> void:
	if not OS.is_debug_build():
		return
	_debug_at_boss = false
	print("[opening] start fighter=%s" % _debug_fighter_resource().id)
	run_difficulty = DIFFICULTIES[_debug_difficulty]
	run_chapter = 0
	_start_run(_debug_fighter_resource(), run_difficulty.build_stage(), 1, false, true, _debug_mode)


## Debug shortcut: start directly at the debug chapter's boss.
func start_boss_debug() -> void:
	if not OS.is_debug_build():
		return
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
