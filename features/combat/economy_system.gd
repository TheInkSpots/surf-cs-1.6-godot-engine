class_name EconomySystem
extends RefCounted

## Authentic CS 1.6 Integer-Dollar Economy System (never uses floats for currency).
## - $800 start, $16,000 cap
## - $300 standard / $1,500 Knife kill reward
## - $3,250 elimination / $3,500 C4 objective win payout
## - Consecutive loss bonus scaling: $1400 -> $1900 -> $2400 -> $2900 -> $3400
## - BuyZone + 25s buy window enforcement

const START_CASH: int = 800
const MAX_CASH: int = 16000
const BUY_WINDOW_SECONDS: float = 25.0

const PRICE_KEVLAR: int = 650
const PRICE_KEVLAR_HELMET: int = 1000
const PRICE_HELMET_UPGRADE: int = 350
const PRICE_DEFUSE_KIT: int = 400

const LOSS_BONUSES: Array[int] = [1400, 1900, 2400, 2900, 3400]

var t_loss_streak: int = 0
var ct_loss_streak: int = 0
var buy_time_remaining: float = BUY_WINDOW_SECONDS

func reset_match() -> void:
	t_loss_streak = 0
	ct_loss_streak = 0
	buy_time_remaining = BUY_WINDOW_SECONDS

func start_round() -> void:
	buy_time_remaining = BUY_WINDOW_SECONDS

func step_buy_timer(dt: float) -> void:
	if buy_time_remaining > 0.0:
		buy_time_remaining = maxf(buy_time_remaining - dt, 0.0)

func can_buy(in_buy_zone: bool, is_surf_map: bool) -> bool:
	if is_surf_map:
		return true
	return in_buy_zone and buy_time_remaining > 0.0

static func clamp_cash(amount: int) -> int:
	return clampi(amount, 0, MAX_CASH)

func compute_round_payouts(winner_team: int, reason: StringName) -> Dictionary:
	var win_payout: int = 3500 if (reason == &"c4_detonated" or reason == &"c4_defused") else 3250
	var t_payout: int = 0
	var ct_payout: int = 0

	if winner_team == SourceConstants.Team.TERRORIST:
		t_loss_streak = 0
		ct_loss_streak = mini(ct_loss_streak + 1, LOSS_BONUSES.size() - 1)
		t_payout = win_payout
		ct_payout = LOSS_BONUSES[ct_loss_streak]
	elif winner_team == SourceConstants.Team.COUNTER_TERRORIST:
		ct_loss_streak = 0
		t_loss_streak = mini(t_loss_streak + 1, LOSS_BONUSES.size() - 1)
		ct_payout = win_payout
		t_payout = LOSS_BONUSES[t_loss_streak]

	return {
		SourceConstants.Team.TERRORIST: t_payout,
		SourceConstants.Team.COUNTER_TERRORIST: ct_payout,
	}
