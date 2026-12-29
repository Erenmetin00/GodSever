# Phase 3 report: player

Branch `phase-03/player`, started from `721357b`. Tested with the sample weapon of the tests; the real data of the new actions were not merged yet.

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
- Recordings are version 3. Version 2 loads, without a soft target. Version 1 was already refused before.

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
- `pwsh tools/run_tests.ps1`: see the last section.

## Not tested or missing

- Real data, clips and paths of PL, HC, TH, AH, WA. A real `Enemy` as Sever victim: its side belongs to the enemies branch; tests use `DummyActor`.
- Nobody has played it by hand. No performance measurement.
- Weapons whose `h` has less than 20f startup (all others but the Greatsword) cannot charge this way; needs a decision in Phase 4.

## Feel risk

Without a lock, Toward is relative to Kael's facing. While running, Heavy therefore gives TH as soon as the weapon has one, where Phase 2 gave H, and a charge can only begin with the stick in neutral or sideways. This follows the design, but the owner should try it.

## Last full run

`pwsh tools/run_tests.ps1` on the final code, with other agents working on the same computer: lint 295 scripts without errors or warnings, frame data 16 actions clean, unit 239 of 239, integration 417 of 417, combat acceptance 86 of 86, 100 identical replays. **Not green**, because of two tests outside this branch. Both also misbehave on `721357b`:

- `tests/acceptance/test_reference_camera.gd :: test_camera_stays_out_of_walls_at_20_points` failed in every run, also on `721357b` (1 of 1). Engine warning: an interpolated Camera3D is moved outside the physics process. It uses only the reference rig of the tests.
- `tests/scenarios/test_reference_scenario.gd :: test_randomness_outside_the_arena_is_caught` fails by chance. Its global randomness gives the recorded fight again in 8 of 120 replays on `721357b` and 11 of 120 here (temporary test). It passed in the full run before. It should compare several replays.
