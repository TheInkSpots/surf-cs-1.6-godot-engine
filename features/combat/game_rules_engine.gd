class_name GameRulesEngine
extends RefCounted

## 4-Phase CS 1.6 Round State Machine:
## 1. INVULNERABLE_TIME (4.0s): Spawn protection grace period (move, orient, buy)
## 2. LIVE_ROUND (115.0s / 1:55): Standard combat & objective clock
## 3. BOMB_PLANTED (45.0s): Overrides round clock with C4 fuse countdown
## 4. ROUND_END (5.0s): Displays win banner, settles payouts, triggers next round

signal round_reset_requested()
signal c4_detonated_requested()

const INVULNERABLE_DURATION: float = 4.0
const LIVE_ROUND_DURATION: float = 115.0
const BOMB_FUSE_DURATION: float = 45.0
const ROUND_END_DURATION: float = 5.0

var map_type: int = SourceConstants.MapType.SURF
var phase: int = SourceConstants.RoundPhase.INVULNERABLE_TIME
var phase_timer: float = INVULNERABLE_DURATION
var t_score: int = 0
var ct_score: int = 0
var round_number: int = 1
var is_c4_planted: bool = false
var planted_site: StringName = &""
var _round_settled: bool = false

func reset_match(new_map_type: int) -> void:
	map_type = new_map_type
	t_score = 0
	ct_score = 0
	round_number = 1
	start_round()

func start_round() -> void:
	is_c4_planted = false
	planted_site = &""
	_round_settled = false
	if map_type == SourceConstants.MapType.SURF:
		phase = SourceConstants.RoundPhase.LIVE_ROUND
		phase_timer = 0.0
	else:
		phase = SourceConstants.RoundPhase.INVULNERABLE_TIME
		phase_timer = INVULNERABLE_DURATION
	EventBus.round_phase_changed.emit(phase, phase_timer, t_score, ct_score)

func is_spawn_protected() -> bool:
	return phase == SourceConstants.RoundPhase.INVULNERABLE_TIME

func on_c4_planted(site: StringName) -> void:
	if phase != SourceConstants.RoundPhase.LIVE_ROUND and phase != SourceConstants.RoundPhase.INVULNERABLE_TIME:
		return
	is_c4_planted = true
	planted_site = site
	phase = SourceConstants.RoundPhase.BOMB_PLANTED
	phase_timer = BOMB_FUSE_DURATION
	EventBus.round_phase_changed.emit(phase, phase_timer, t_score, ct_score)
	EventBus.bomb_status_changed.emit(&"planted", site, 0.0, phase_timer)
	EventBus.toast_requested.emit("The bomb has been planted at Site %s!" % String(site).to_upper(), Color(1.0, 0.35, 0.25))

func on_c4_defused() -> void:
	if not is_c4_planted or _round_settled:
		return
	is_c4_planted = false
	_enter_round_end(SourceConstants.Team.COUNTER_TERRORIST, &"c4_defused")

func step_tick(dt: float, alive_t: int, alive_ct: int, total_t: int, total_ct: int) -> void:
	if map_type == SourceConstants.MapType.SURF:
		return

	phase_timer = maxf(phase_timer - dt, 0.0)

	match phase:
		SourceConstants.RoundPhase.INVULNERABLE_TIME:
			if phase_timer <= 0.0:
				phase = SourceConstants.RoundPhase.LIVE_ROUND
				phase_timer = LIVE_ROUND_DURATION
				EventBus.round_phase_changed.emit(phase, phase_timer, t_score, ct_score)
		SourceConstants.RoundPhase.LIVE_ROUND:
			if total_t > 0 and total_ct > 0:
				if alive_t == 0:
					_enter_round_end(SourceConstants.Team.COUNTER_TERRORIST, &"elimination")
					return
				elif alive_ct == 0:
					_enter_round_end(SourceConstants.Team.TERRORIST, &"elimination")
					return
			if phase_timer <= 0.0:
				_enter_round_end(SourceConstants.Team.COUNTER_TERRORIST, &"time_expired")
		SourceConstants.RoundPhase.BOMB_PLANTED:
			EventBus.bomb_status_changed.emit(&"planted", planted_site, 0.0, phase_timer)
			# While C4 is planted, CT elimination still ends the round for T,
			# but T elimination does NOT auto-win for CT (CT must defuse!).
			if total_ct > 0 and alive_ct == 0:
				_enter_round_end(SourceConstants.Team.TERRORIST, &"elimination")
				return
			if phase_timer <= 0.0:
				c4_detonated_requested.emit()
				_enter_round_end(SourceConstants.Team.TERRORIST, &"c4_detonated")
		SourceConstants.RoundPhase.ROUND_END:
			if phase_timer <= 0.0:
				round_number += 1
				round_reset_requested.emit()

func _enter_round_end(winner_team: int, reason: StringName) -> void:
	if _round_settled:
		return
	_round_settled = true
	if winner_team == SourceConstants.Team.TERRORIST:
		t_score += 1
	elif winner_team == SourceConstants.Team.COUNTER_TERRORIST:
		ct_score += 1
	phase = SourceConstants.RoundPhase.ROUND_END
	phase_timer = ROUND_END_DURATION
	EventBus.round_phase_changed.emit(phase, phase_timer, t_score, ct_score)
	EventBus.round_ended.emit(winner_team, reason, t_score, ct_score)
