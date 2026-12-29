# Phase 1 Plan: movement and camera

Canonical for this phase only. Acceptance criteria: PHASE_0_REPORT.md §11 and Roadmap, Phase 1.
Not in this phase: attacks, enemies, i-frames, final art.

## File ownership

Only the owner edits a file. Needing a change elsewhere means reporting it, not making it.

| Owner | Files |
|---|---|
| Lead | `project.godot`, `export_presets.cfg`, `docs/`, `data/`, `src/core/`, `src/actors/player/{player_intent,intent_source,movement_config}.gd`, `src/actors/player/input/buffered_input.gd`, `src/camera/camera_config.gd`, `src/world/`, `scenes/test/movement_room.*`, `tests/helpers/`, `tests/unit/core/`, Blender test |
| Input | `src/actors/player/input/*` (except `buffered_input.gd`), `tests/unit/input/`, `tests/integration/input/` |
| Movement | `src/actors/player/{player,motor}.gd`, `src/actors/player/states/`, `scenes/player/`, `tests/unit/movement/`, `tests/integration/movement/` |
| Camera | `src/camera/*` (except `camera_config.gd`), `scenes/camera/`, `scenes/test/camera_course.*`, `tests/unit/camera/`, `tests/integration/camera/` |
| QA | `tools/`, `src/debug/`, `scenes/debug/`, `tests/acceptance/`, `tests/performance/` |

## Contracts

The signatures in the committed stubs are fixed. Adding public members is allowed; changing or removing them is not.

- **Tick order inside `Player._physics_process`:** `intent_source.sample()`, `clock.advance()`, state machine, `Motor`.
- **Movement is a pure function** of intent, buffer, config and world. No access to `Input`, camera or HUD.
- `CameraRig` works in `_process` and follows `get_global_transform_interpolated()`. `TargetingService.tick` is called by the scene once per physics tick.
- Presses go through `InputBuffer`. Continuous values go through `PlayerIntent`.
- All code must work at 60 and 120 physics ticks per second. Convert with `CombatClock`.
- World geometry uses layers 1 and 5; Player is layer 2 with mask 1.

## Interpretations of open points

| Topic | Rule for Phase 1 |
|---|---|
| Buffer families | attack (light, heavy, weapon art), defence (dash, guard), movement (jump), divine (essences, sever, curse release), and a separate one for weapon switching, so that switch followed by attack keeps both |
| Leaving a dash | Jump from frame 10, the first frame after the i-frames; anything else at the end. A buffered dash chains when the dash ends |
| Dash without direction | Along Kael's facing |
| Sprint | Holding dash when a ground dash ends starts sprinting; releasing it or stopping ends it |
| Integration | Heights and times must be within ±2%, so gravity is integrated exactly (trapezoid), not with plain Euler |
| Gravity in the air dash | Suspended for its duration |
