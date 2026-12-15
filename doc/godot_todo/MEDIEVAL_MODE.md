# TF2 Medieval Mode — Design & Gameplay Guide

## 1. Overview
**Medieval Mode** (`SourceConstants.MapType.MEDIEVAL`) is a non-Bomb game mode inspired by **Team Fortress 2's DeGroot Keep / Medieval Mode**. It bans all modern firearms, HE grenades, and C4 explosives, restricting both players and AI bots to melee weapons and medieval-themed gear (Longbows, War Shields, Claymore Broadswords, and War Banners).

### Activation
- **Automatic on Medieval maps**: Selecting `medieval_keep` in the Start Menu or Pause Menu automatically enables `MapType.MEDIEVAL` (`default_bots_enabled = true`).
- **Optional Toggle on any map**: Enable **"TF2 Medieval Mode (Melee / Bows / Shields Only)"** in the Start Menu or `[ESC]` Pause Menu to play Medieval rules on `de_dust2` or any Surf map.
- **Firearm & Explosive Ban**: All hitscan firearms, HE grenades, C4, and ground gun pickups are stripped on spawn and blocked in the Buy Menu (`[B]` displays only the Medieval Armory + Chainmail/Kevlar).

---

## 2. Medieval Arsenal & Controls

Players spawn with the full 4-slot Medieval loadout (defaulting to Slot 3 **Claymore Broadsword + Off-Hand Chargin' Shield**):

| Slot | Item (`StringName`) | Primary (`LMB`) | Secondary (`RMB`) | Key Mechanics |
| --- | --- | --- | --- | --- |
| `[1]` | **Huntsman Longbow** (`&"longbow"`) | Hold to draw (`0–0.85s`), release to fire | — | Fires a gravity-arced physical `ArrowProjectile` (`45–120` dmg, `26–54 m/s`, `4.0x` headshot multiplier, sticks in walls/props). Movement slows to `68%` while drawing. |
| `[2]` | **Chargin' Shield** (`&"shield"`) | Shield bash (`55` dmg, `2.4m` reach) | **Demoknight Shield Charge** | Passive **`35%` damage reduction** while equipped. Charge bursts forward at `650 u/s` for `1.1s` (`6s` cooldown) with `+12°` FOV punch, bashing enemies on contact (`55` dmg). |
| `[3]` | **Claymore Broadsword + Off-Hand Shield** (`&"sword"`) | Fast cleave (`55` dmg, `3.0m` reach, `0.60s`) | **Shield Charge** (when off cooldown) / Heavy strike (`95` dmg) | **Dual-wield Demoknight stance** (see §3 below): holds Broadsword in right hand and Chargin' Shield on left arm simultaneously. |
| `[4]` | **Buff War Banner** (`&"banner"`) | Blow War Horn (`war_horn` SFX) | — | Grants **8s buff**: **`+35%` damage** (arrows & sword) and **`+20%` movement speed** (`20s` cooldown). |

---

## 3. TF2 Demoknight Dual-Wield (Sword + Off-Hand Shield)
When Slot 3 (**Claymore Broadsword**) is equipped while carrying Slot 2 (**Chargin' Shield**):
1. **Simultaneous Viewmodel & 3P Rig**:
   - First-person (`ViewmodelRig`) renders the Claymore Broadsword in the right hand and the Chargin' Shield strapped to the left forearm (`_offhand_shield`). During a Shield Charge, the off-hand shield raises and braces forward toward center screen.
   - Third-person (`CharacterAnimRig`) mounts the kite shield on `ArmLeftPivot` while the right arm swings the Broadsword, so Knight bots visually dual-wield sword + shield as well.
2. **Passive Defense**: `WeaponSystem.is_holding_shield()` stays active while wielding the Broadsword with a shield in Slot 2, granting continuous `35%` damage reduction without switching slots.
3. **Charge -> Crit Combo Loop**:
   - Press **RMB** directly while holding the Broadsword to launch a **Shield Charge** (`650 u/s`, `1.1s`, `6s` cooldown).
   - Charging grants a **`2.0s` Charge-Crit window** (`_charge_crit_timer`).
   - Swinging the Broadsword (**LMB**) during or right after the charge lands a **`165` damage critical strike** (`223` dmg with War Banner active!).
   - While Shield Charge is on cooldown, **RMB** performs a `95` damage heavy overhead strike.

---

## 4. Medieval Bots & `medieval_keep` Map
- **Bot Classes (`BotController`)**:
  - **Knights** (even `actor_id`): Equip `&"sword"` + visual off-hand shield, rush aggressively into melee range (`< 3.1m`), and cleave with `sword_swing` SFX + upper-body slash animation.
  - **Archers** (odd `actor_id`): Equip `&"longbow"` and fire gravity-arced `ArrowProjectile`s with `bow_release` SFX from mid/long range.
- **Castle Arena (`features/maps/medieval_keep.gd`)**:
  - Stone courtyard with RED (South) & BLU (North) spawns and Buy Zones.
  - Central elevated **Castle Bridge** (`y = 3.2m`) with smooth 16u stairs on both sides.
  - West & East **Archer Watchtowers** (`y = 6.0m`) with climbable CS 1.6 fast-ladders.
  - Recessed swimmable **Castle Moat** with floating wooden crates + destructible courtyard cover + 10-node `NavGraph`.

---

## 5. Architecture & File Map
- `common/source_constants.gd` — `MapType.MEDIEVAL = 2`
- `features/weapons/weapon_data.gd` & `weapon_catalog.gd` — `FireKind.BOW`, `SHIELD`, `BANNER` + 4 medieval weapon definitions
- `features/weapons/arrow_projectile.gd` — Swept per-tick gravity-arced arrow projectile
- `features/weapons/weapon_system.gd` — Bow draw, Shield Charge, Sword+Shield dual-wield (`has_shield()`, `is_holding_shield()`), Charge-Crit, War Banner buff
- `features/weapons/viewmodel_rig.gd` — Detailed procedural models + `_offhand_shield` dual-wield & charge-brace animation
- `features/player/player_controller.gd` — `35%` shield damage reduction, `650 u/s` charge sprint + bash raycast, `+12°` charge FOV punch
- `features/combat/character_anim_rig.gd` & `bot_controller.gd` — 3P Sword+Shield Knight & Longbow Archer bots
- `features/maps/medieval_keep.gd` — Castle courtyard arena
- `features/ui/start_menu.gd`, `pause_menu.gd`, `buy_menu.gd`, `main.gd` — Mode toggle, map selection, and firearm ban enforcement
