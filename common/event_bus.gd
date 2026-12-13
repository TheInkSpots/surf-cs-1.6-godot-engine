## Global Event Bus (Autoload: EventBus)
## Strongly-typed Signal Bus (< 15 lifecycle signals) for system decoupling.
## Uses StringName and integer IDs rather than raw Node references.
extends Node

# --- Match & Round Signals ---
signal map_loaded(map_id: StringName, map_type: int)
signal round_phase_changed(phase: int, time_left: float, t_score: int, ct_score: int)
signal round_ended(winner_team: int, reason: StringName, t_score: int, ct_score: int)

# --- Combat & Economy Signals ---
signal actor_killed(killer_id: int, killer_name: String, victim_id: int, victim_name: String, weapon_id: StringName, headshot: bool)
signal player_vitals_changed(health: int, armor: int, has_helmet: bool, has_defuse_kit: bool, cash: int, in_buy_zone: bool, buy_time_left: float)
signal player_weapon_changed(weapon_id: StringName, display_name: String, clip: int, reserve: int, zoom_level: int, silenced: bool, burst: bool)
signal hitmarker_triggered(is_headshot: bool, is_kill: bool)

# --- Objective & Surf Telemetry Signals ---
signal bomb_status_changed(state: StringName, site: StringName, progress: float, time_left: float)
signal surf_telemetry_updated(speed_hu: float, strafe_sync: float, on_ramp: bool, run_time: float, pb_time: float, stage: int)
signal toast_requested(message: String, color: Color)

# --- UI Request Signals (Signal Up, Call Down) ---
signal buy_item_requested(item_id: StringName)
signal map_change_requested(map_id: StringName)
signal settings_changed(config: Dictionary)
