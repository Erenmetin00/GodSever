# Phase 3 report: player

Branch `phase-03/player`, started from `721357b`, with `feature/phase-03` merged (real Greatsword data, camera, enemies). Rules are tested with the sample weapon of the tests; `test_real_greatsword.gd` plays HC, PL, TH, AH, WA and Sever with the real data against a real Levy at 60 and 120 Hz.

## What exists

| Topic | Behaviour |
|---|---|
| Pause string (I-21) | `ActionData.pause_*` of the running or ended attack. For L2: Light on its frame 35 to 51 gives PL, 21 to 34 L3, from 52 L1. Counts in Kael's own time, so hitstop does not use it up |
| Charge, HC (I-20) | Slot `h` starts at once. Still held after frame 20: state `charge`. Release starts slot `hc` on frame 21, by itself after 60f |
| Carried Charge (I-23) | One dash, jump or fall. Release during a dash starts HC from dash frame 10, in the air after landing |
| TH, AH, WA | Slots `th`, `ah`, `wa`. Missing slot: Toward + Heavy gives `h`; the others wait in the buffer |
| Plunge (I-22) | Height held for the startup, then 28 m/s. `ActionRunner` stops before the last hit group until `land()`; meanwhile the last frames of the fall are swept again, each target once per group. Ends after 120f without ground |
| WA stance (I-24) | `DefenseComponent.set_absorb()` is raised once for the absorb frames |
| Facing | Lock, soft target, stick |
| Sever (I-29) | State `sever`. 75f, kill on 45, any legal action from frame 31 on skips and kills at once |

SW has no input (I-25).

## Public API

- Signals of `Player`: `charge_started`, `charge_level_reached(level)`, `charge_ended(is_released)`, `plunge_landed`, `sever_started(victim)`, `sever_ended(is_completed)`. The kill itself is `context.severed`.
- Read: `charge_level()` (0 = none), `charge_progress()` (0..1), `is_charge_carried()`, `sever_frame()`, `current_state()` with the new `STATE_CHARGE` and `STATE_SEVER`.
- `ActionRunner`: `land()`, `has_landed()`, `is_waiting_for_ground()`.
- **No action runs in `charge` and `sever`.** Visuals must take the pose from the state: HC at frame 20 for the hold, a Sever clip by `sever_frame()`.
- `aim_direction_provider` gets a zero vector while the stick means Back.
- `Player.view_yaw()`: yaw of the picture (I-30), from `PlayerIntent.screen_yaw`, filled by `PlayerInput.screen_yaw_provider` (Callable() -> float, fallback camera yaw). Sources that do not set it mean `view_yaw`. The stick keeps `view_yaw`.
- Sever asks `victim.is_severed_by(self)` right after `begin_sever` and in every tick; false ends the state.
- Recordings are version 3 and contain soft target and screen yaw. Version 2 loads without both. Version 1 was already refused before.

## Decisions to confirm

1. Sever follows the cancel rule of weapon arts, only on the ground, at most 1.5 m difference in height. "60 degrees" is to each side.
2. Kael slides to 1.6 m from the victim in the first 10f. 14f hitstop at the kill (Combat Design 6.2), none on a skip.
3. Teleport or removal of Kael before the kill frees the victim, also after frame 30.
4. Riposte on a carried HC halves the 18f that are left: 9 of them are skipped.
5. While carried, any attack, guard, Sever or hit drops the charge. In the hold Kael turns to lock or stick, never to a soft target.
6. TH and BH do not charge when held.

New numbers are in `data/player/player_combat_config.tres` and provisional.

## Measured

- Existing feel: a temporary test (not committed) played 40 s of random taps (Light, Heavy, Back + Heavy, dash, jump, guard) with the real Greatsword against a Levy, 3 runs at 60 Hz and 2 at 120 Hz. Position, speed, yaw, state, action, frame and health of every tick had the same SHA-256 before (`721357b`) and after the change. It did not cover Toward + Heavy, held Heavy or soft targets.
- Tests: see the last section.

## Not tested or missing

- Clips. WA absorbing the hit of a real enemy (tested with resolver and hand-made hits). Sever of Shieldbearer and Lancer. The new input actions in the playable room.
- Nobody has played it by hand. No performance measurement.
- Weapons whose `h` has less than 20f startup (all others but the Greatsword) cannot charge this way; needs a decision in Phase 4.

## Feel risk

Without a lock, Toward is relative to Kael's facing. While running, Heavy therefore gives TH as soon as the weapon has one, where Phase 2 gave H, and a charge can only begin with the stick in neutral or sideways. This follows the design, but the owner should try it.

## Last runs

After the merge, `integration` was run folder by folder, because `tests/integration/hits` never ends (below).

- Green: frame data (26 actions), unit 318, and the integration folders camera 93, encounters 10, feedback 71, style 28, ui 7, input 35, movement 63, pipeline 6, player_combat 132, weapons 12, world 23; acceptance 85 and 86. Lint: no error, one warning (`enemy.gd` has more than 300 lines).
- **Red because of this branch, tests of other owners:**
  - `tests/integration/hits/test_greatsword_reach.gd`: `_plunge()` moves `elapsed` by hand and never calls `runner.land()`, so its loop does not end. With `runner.land()` in place of `runner.elapsed = hold` after the landing, a copy passed 9 of 9.
  - `tests/integration/enemies/test_against_kael.gd :: test_the_lunge_stops_at_a_ledge`: Kael now says where he looks, and the Lancer stands behind the view. With `source.view_yaw = PI` in `_duel()`, a copy passed.
  - `tests/scenarios/test_fight_scenario.gd` (3 tests, so no determinism runs): none of the seeds 1 to 10 gives a lively fight. Green on `472c312`, a state of `feature/phase-03` without this branch (`38dca1a`, the last one, was not run). Cause: Heavy in the air is now a plunge, which changes the scripted fights. Without the plunge exactly one of the 10 seeds is lively, so the margin was thin before; the Levy hits only 1 to 3 times in 20 s. Of the seeds 1 to 60, 24, 38 and 54 are lively, and 25 of 25 replays of seed 24 were identical. The 100 runs of the acceptance are missing until the test searches more seeds.
- **Unstable without this branch too:**
  - `test_reference_camera.gd :: test_camera_stays_out_of_walls_at_20_points`: failed on `721357b` and in most runs here, passed in the last one. Engine warning about an interpolated Camera3D moved outside the physics process.
  - `test_reference_scenario.gd :: test_randomness_outside_the_arena_is_caught`: fails by chance. Its randomness repeats the recording in 8 of 120 replays on `721357b`.
