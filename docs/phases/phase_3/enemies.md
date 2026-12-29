# Phase 3 report: enemies

Branch `phase-03/enemies`. All bodies, weapons and the shield are **G0 placeholders**.

## What exists

| Topic | Where |
|---|---|
| Juggle weight (I-26, I-27) | `src/combat/defence/juggle_weight.gd`, `src/actors/enemies/enemy_reactions.gd` |
| Guard value, frontal shield | `src/combat/defence/guard_value_component.gd`, `Enemy.defence_against()` |
| Broken, victim's side of Sever (I-28, I-29) | `Enemy`, `states/enemy_severed_state.gd`; cracked diamond above the health bar |
| Tokens, view cone (I-30), queue | `src/combat/attack_tokens.gd`, `src/actors/enemies/enemy_senses.gd` |
| Shieldbearer (300 / 30, guard value 70), Lancer (260 / 20) | `data/enemies/`, `scenes/enemies/`; same `Enemy` class, configuration only |
| Encounters | `src/world/encounter*.gd`, `data/encounters/encounter_{levies,shield_wall,lance_and_shield}.tres` |

| Attack | Startup / Active / Recovery | Power | Class | Range |
|---|---|---|---|---|
| `shieldbearer_swing` | 34 / 4 / 40 | 85 | Normal | to 2.3 m |
| `shieldbearer_crush` | 48 / 5 / 50 | 150 | Crushing | to 2.5 m |
| `lancer_thrust` | 32 / 4 / 38 | 80 | Normal | to 4.0 m |
| `lancer_lunge` | 40 / 10 / 48 | 120 | Normal | 2.6 to 6.0 m, advances up to 7.2 m |

## Public API

- `Enemy.juggle_share()` 0..1, `is_shield_raised()`, `guard` (null without a shield), `is_broken()`, `can_be_severed()`, `leave_fight()`.
- Sever: `begin_sever(by)` does nothing if `can_be_severed()` is false. **The attacker asks `is_severed_by(self)`** right after it and in every tick; false means that the victim left or was released. `end_sever(by, completed)` from anyone else is ignored. A freed, dead or removed attacker releases the victim in the victim's next tick.
- `AttackTokens`: `acquire`, `release`, `count`, `holds`, `has_room`, `has_turn`, `limit`, static `is_in_view(place, player_place, view_yaw)`.
- `Encounter`: `prepare(director)`, `start()`, `reset()`, `phase()`, `alive()`, `remaining()`; signals `started`, `wave_started(number)`, `enemy_arrived(enemy)`, `completed`.

## Placing an encounter in the playable room (lead)

1. Add an `Encounter` node where the middle of the fight is (free ground, 9 m around it) and set `data`.
2. In the room's `_ready`, after the director exists: `encounter.prepare(director)`. It creates all enemies, so it belongs into loading.
3. `encounter.start()` from a trigger area or a key. `encounter.reset()` in `restart()`; then `start()` works again.
4. Call `reset()` between ticks, not inside a hit or death signal. The dummies and the Levy of the room count towards the 8 active enemies, and the sparring dummy takes a token when it attacks.

## Decisions to confirm

- **Weight also counts on the ground after a fall**, for hits that knock the enemy down again or stop it from getting up. I-26 names only airborne targets, but then repeated knockdowns would keep it down for ever, against I-27. At 100 such an enemy ignores reactions until it stands. Damage and hitstop stay.
- A slam still drives a full target down, because that only shortens the fall.
- Guard value 70 is my number: one Condemn (36, doubled) breaks it, the light string needs 7 contacts. It does not recover before it breaks. The shield covers 70 degrees to either side and opens 14 to 20 frames before the enemy's own hit.
- A flinch during the 90f of a broken guard does not shorten them. Launching is possible then.
- No Sever on an airborne enemy. Dummies never become Broken.
- An enemy steps forward only when its turn comes; off the screen it walks towards the view. The cone uses distance and field of view of `camera_config.tres` at 16:9; other aspects or a changed field of view are not considered.
- The pool holds one body per spawn, outside the scene tree. Nothing is reused within a fight.

## Measured

`pwsh -NoProfile -File tools/run_tests.ps1 -Suites lint,framedata,unit,integration` (headless, debug build, other agents running on the same computer):

| What | Result |
|---|---|
| Bringing in one enemy, median of 60, bare arena | Levy 0.396 → 0.095 ms, Shieldbearer 0.494 → 0.110 ms, Lancer 0.499 → 0.112 ms |
| The same in the combat room with feedback, Levy | 0.563 → 0.193 ms |
| Single slowest arrival, new / prepared | Levy 2.959 / 0.381 ms, Shieldbearer 9.422 / 0.211 ms, **Lancer 6.085 / 29.185 ms**, combat room 42.523 / 1.110 ms. On a loaded computer; the cause of the 29 ms is not known |
| Random launches, knockdowns and light hits every 3 to 30 frames | Always stood up again; longest time without standing 268 frames at 60 Hz, 256 at 120 Hz |
| 8 enemies, 2 tokens, 2000 frames | 5 to 6 attacks each, never more than 2 at once |
| Waiting enemies | 29 of 388 samples of 20 frames (7.5%) without movement; never farther than 3.8 m |
| Lunge against Kael running straight back from 4.2 m | hits; a late side step avoids it |

The Levy is unchanged when it fights alone: four traces of 2500 ticks (state, place, facing, with hits and launches, seeds 1 to 4, one at 120 Hz) had the same MD5 as commit `721357b`. That was a one-off comparison with a temporary test, it is not in the repository.

One windowed picture was looked at: silhouettes, broken shield, diamond and full darkening are distinguishable.

## Full suite

`pwsh -NoProfile -File tools/run_tests.ps1`: everything green except `test_reference_camera.gd :: test_camera_stays_out_of_walls_at_20_points` (engine warning about an interpolated Camera3D). It fails in the same way on the unchanged commit `721357b`.

## Not tested

- Played by a person: difficulty, readability, feel of both enemies. All their numbers are first guesses.
- **I-30 in the real game: inactive until `Player.view_yaw()` exists.** Tested only with a stand-in that has the method.
- Sever together with the real player side, which is built in another branch.
- Arrival cost in a rendered release build, so K-26 is not closed. Prepared arrivals still create one `TelegraphView`.
- Uneven ground, walls and narrow rooms; there is no navigation before Phase 5.
- Picture at 120 Hz, colour-blind simulation, the 64 px silhouette test.
