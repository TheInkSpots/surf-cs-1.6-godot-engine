## Global Event Bus (Autoload: EventBus)
## Strongly-typed Signal Bus (< 15 lifecycle signals) for system decoupling.
## Uses StringName and integer IDs rather than raw Node references.
extends Node

# --- Match & Round Signals ---
signal map_loaded(map_id: StringName, map_type: int)
signal round_phase_changed(phase: int, time_left: float, t_score: int, ct_score: int)
signal round_ended(winner_team: int, reason: StringName, t_score: int, ct_score: int)

# --- Combat & Economy Signals ---
signal actor_killed(killer_id: int, killer_name: String, victim_id: int, victim_name: String, weapon_id: StringName, headshot: bool, dmg_info: Dictionary)
signal damage_dealt(attacker_id: int, victim_id: int, amount: int)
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

## Computes major (highest damage) and minor (second-highest >= 15 dmg) contributors
## from a victim's per-attacker damage ledger: {attacker_id: {"name": String, "dmg": int}}.
static func summarize_damage_ledger(ledger: Dictionary, killer_team: int, victim_team: int) -> Dictionary:
	var entries: Array[Dictionary] = []
	for aid: Variant in ledger.keys():
		var rec: Dictionary = ledger[aid]
		var amt: int = int(rec.get("dmg", 0))
		if amt > 0:
			entries.append({"id": int(aid), "name": String(rec.get("name", "?")), "dmg": amt})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["dmg"]) > int(b["dmg"]))

	var out := {
		"killer_team": killer_team,
		"victim_team": victim_team,
		"major_id": -1,
		"major_name": "",
		"major_dmg": 0,
		"minor_id": -1,
		"minor_name": "",
		"minor_dmg": 0,
	}
	if entries.size() >= 1:
		out["major_id"] = int(entries[0]["id"])
		out["major_name"] = String(entries[0]["name"])
		out["major_dmg"] = int(entries[0]["dmg"])
	if entries.size() >= 2 and int(entries[1]["dmg"]) >= 15:
		out["minor_id"] = int(entries[1]["id"])
		out["minor_name"] = String(entries[1]["name"])
		out["minor_dmg"] = int(entries[1]["dmg"])
	return out
