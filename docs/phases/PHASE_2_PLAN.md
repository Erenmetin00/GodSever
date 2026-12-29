# Phase 2 Plan: core combat framework

Canonical for this phase only. Acceptance: Roadmap, Phase 2. Numbers: Combat Design, Weapon Bible §2, Boss Bible §12.

**Priority set by the owner:** combat feel, weight of attacks, input precision, hit feedback.

**In scope:** ActionRunner, clocks, hit detection, resolver, damage, poise, perfect dodge, parry, guard, Riposte; Greatsword L1–L4, H, BH, DL, AL1–AL3; training dummy; one enemy (Levy); feel kit; frame data linter; frame step with combat info.
**Not in scope:** charge, TH, PL, AH, WA, SW, soft targeting, juggle weight, Defiance, Sever, AnimationTree, tokens, encounters (Phase 3); Ichor gauge, essences (Phase 4); Resolve (Phase 6).

## File ownership

Only the owner edits a file. Needing a change elsewhere means reporting it, not making it. New files go into owned folders.

| Owner | Files |
|---|---|
| Lead | `project.godot`, `export_presets.cfg`, `docs/`, `AGENTS.md`, `src/core/`, `src/world/`, `scenes/test/` (except below), `src/combat/{combat_actor,combat_director,combat_context,weapon_data}.gd`, `src/combat/actions/`, all data classes in `src/combat/hits/` and `src/combat/defence/` (`*_data`, `*_config`, `*_state`, `hit_request`, `hit_result`, `hit_event`), `health_component.gd`, `poise_component.gd`, `data/combat/defense_config.tres`, `src/actors/movement_config.gd`, `src/actors/player/player_intent.gd` |
| Rules | `src/combat/hits/hit_resolver.gd`, `src/combat/hits/damage_formula.gd`, `src/combat/defence/defense_component.gd`, `src/combat/lint/`, `tools/lint_frame_data.gd`, `tests/unit/combat/rules/` |
| Hits | `src/combat/hits/hit_scanner.gd` and helpers `src/combat/hits/scan_*.gd`, `src/weapons/`, `scenes/weapons/`, `data/weapons/`, `tests/unit/combat/hits/`, `tests/integration/hits/`, `tests/integration/weapons/` |
| Player | `src/actors/player/` (except `player_intent.gd`), `src/actors/motor.gd`, `scenes/player/`, `tests/integration/player_combat/`, existing `tests/**/movement`, `tests/**/input`, `tests/helpers/` |
| Enemy | `src/actors/enemies/`, `scenes/enemies/`, `data/enemies/`, `src/ui/`, `scenes/ui/`, `tests/**/enemies/` |
| Feel | `src/vfx/`, `src/audio/`, `src/feedback/`, `scenes/vfx/`, `assets/audio/`, `assets/vfx/`, `data/combat/feedback/`, `data/audio/`, `default_bus_layout.tres`, `tools/audio/`, `src/camera/`, `scenes/camera/`, `data/camera/`, `tests/**/feedback/`, existing `tests/**/camera` |
| QA | `tools/*` (except `tools/audio`, `tools/blender`, `tools/lint_frame_data.gd`), `src/debug/`, `scenes/debug/`, `tests/acceptance/`, `tests/performance/`, `tests/scenarios/` |

## Contracts

- `CombatDirector.tick()` runs all actors: clocks, `decide()`, `move()`, separation, `collect_hits()`, resolve everything from the same snapshots, apply. Actors without a context run their own first three steps.
- `ActionRunner` owns the cancel rules; nobody repeats them.
- `HitResolver.resolve` is pure. `HitEvent` carries the nodes around it.
- Hits, weapon visuals and trails read the same `HitPathData`. A trail that does not match the hit is a bug.
- `Visual` children may be removed without changing any simulation result. Nothing in `_process` influences the simulation.
- `Motor` is the only writer of velocity. Actor scenes: `CombatClock`, `Motor`, `ActionRunner`, `HitScanner`, `DefenseComponent`, `HealthComponent`, optional `PoiseComponent`, `Hurtbox` (Area3D, layer 4, no mask, monitoring off, monitorable on, `owner` is the actor), `Visual`.
- World-space facing is −Z. Everything works at 60 and 120 ticks per second and with fractional frames under slows.
- Randomness only through `context.random`.

## Interpretations of open points

| ID | Topic | Rule for Phase 2 |
|---|---|---|
| I-01 | Attack motion | `ActionData.motion_keys` (frame, metres) instead of the `Curve3D` of the schema, which has no time axis |
| I-02 | Weapon path | One `HitPathData` per action, not per hit, so that hit, visual and trail cannot differ |
| I-03 | Rule 1 against rule 5 of §5.3 | Active frames always win: a launcher that hit can be jump cancelled from the first frame after Active |
| I-04 | Finishers | Attacks wait for Total also after `COMMIT` actions; only arts and essences may follow 8f after Active |
| I-05 | A hit negated by i-frames, guard or parry | Uses up its hit group for this target; it does not strike again when the i-frames end |
| I-06 | Guard break | Guard share of the damage plus the 40f stun, not full damage |
| I-07 | Guard direction | All around; the design names no angle |
| I-08 | Attack facing | Up to 60° during startup, toward the lock, otherwise toward the stick. With *Back* and no lock: keep the facing, since Back selects the launcher |
| I-09 | String memory | A string continues only while its action runs. The pause branch (Phase 3) will need more |
| I-10 | Aerial string | Once per airtime, again after a double jump. Prevents hovering |
| I-11 | Attack motion | Stops at ledges and in front of the first enemy in the way |
| I-12 | Launched enemies | Hits in the air hold them for the same 10f. No juggle weight yet, so endless juggles are possible (Phase 3) |
| I-13 | Enemy at 20% health | Not Broken yet, because Sever is Phase 3 |
| I-15 | Dash and guard | A dash leaves a held guard after the 8 frames of the parry attempt; it does not shorten the 16f after letting go |
| I-16 | Guard tap | Always plays the 8 frames of the parry attempt, so the length of the tap never decides |
| I-17 | Dash attack | From the first frame after the i-frames (ground 10, air 8); an earlier press waits in the buffer |
| I-18 | Aerial pursuit | The jump out of a launcher that hit rises to the launch height and steers to the target until its apex |
| I-19 | Hit immunity | Fairness rule 4 protects Kael only |
| I-14 | Player death | Lies for 90f, then the test room starts again |

## Order

Contracts (lead) → six branches in parallel `phase-02/<name>` → review and merge: rules, hits, player, enemy, feel, QA → integration, tuning, measurements, report.
