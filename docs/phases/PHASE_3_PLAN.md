# Phase 3 Plan: advanced combat and animation

Canonical for this phase only. Acceptance: Roadmap, Phase 3. Numbers: Combat Design, Weapon Bible §2, Boss Bible §12. The feel the owner approved in Phase 2 must not change by accident: existing attack data, movement numbers and feedback stay as they are unless the plan says so.

**In scope:** complete Greatsword (PL, HC with Carried Charge, TH, AH, WA, SW), juggle weight, soft targeting, Defiance, Sever for regular enemies, AnimationTree with G1 clips, extraction of curves and paths, Shieldbearer and Lancer, encounters with tokens, simple saving; K-06, K-07, K-09, K-17, K-19 to K-22, K-24 to K-26.
**Not in scope:** other weapons, weapon switching, Ichor gauge, essences, Salve's healing (Phase 4); Resolve, bosses (Phase 6); navigation meshes (Phase 5).

## File ownership

Only the owner edits a file. Needing a change elsewhere means reporting it, not making it. New files go into owned folders. Tests of other owners that a change makes wrong are reported with the reason.

| Owner | Files |
|---|---|
| Lead | `project.godot`, `export_presets.cfg`, `docs/` (reports of the owners go into `docs/phases/phase_3/<name>.md`), `AGENTS.md`, `src/core/` (except `save/`), `src/world/combat_room.gd`, `src/world/movement_room.gd`, `scenes/test/`, `src/combat/*.gd` (except `attack_tokens.gd`), data classes and resolver in `src/combat/hits/`, `src/combat/defence/` (except new enemy files), `src/actors/movement_config.gd`, `tests/unit/combat/core/`, `tests/unit/combat/rules/`, `tests/integration/world/` |
| Player | `src/actors/player/`, `src/actors/motor.gd`, `src/actors/ground_probe.gd`, `src/combat/actions/action_runner.gd`, `data/player/`, `scenes/player/player.tscn`, `tests/unit/combat/test_action_runner.gd`, `tests/unit/input/`, `tests/unit/movement/`, `tests/integration/{player_combat,movement,input}/`, `tests/helpers/` |
| Weapons | `data/weapons/`, `src/weapons/authoring/`, `src/combat/lint/`, `tools/lint_frame_data.gd`, `tests/unit/combat/hits/`, `tests/integration/hits/`, tests of the linter (`test_action_rules`, `test_frame_data_linter`, `test_weapon_table_rules`, `lint_samples`) |
| Animation | `src/animation/`, `assets/characters/`, `scenes/characters/`, `src/weapons/*.gd`, `scenes/weapons/`, `src/vfx/actor_body_view.gd`, `src/vfx/body_motion*.gd`, `data/combat/feedback/body_motion*.tres`, `tools/blender/`, `tests/integration/{weapons,animation,pipeline}/`, `tests/unit/animation/` |
| Enemies | `src/actors/enemies/`, `scenes/enemies/`, `data/enemies/`, `data/encounters/`, `src/world/encounter*.gd`, `src/combat/attack_tokens.gd`, `src/combat/defence/{juggle_weight,guard_value_component}.gd`, `src/ui/health_bar_3d*`, `scenes/ui/health_bar_3d.tscn`, `tests/**/enemies/`, `tests/**/encounters/`, `tests/unit/combat/core/test_attack_tokens.gd` |
| Camera | `src/camera/`, `scenes/camera/`, `data/camera/`, `tests/**/camera/` |
| Style | `src/combat/style/`, `data/combat/style/`, `src/core/save/`, `src/ui/` and `scenes/ui/` (except the health bar), `src/feedback/`, `src/audio/`, `src/vfx/` (except the files above), `scenes/vfx/`, `assets/audio/`, `assets/vfx/`, `data/audio/`, `data/combat/feedback/` (except `body_motion*`), `tools/audio/`, `tests/**/{style,save,ui,feedback}/` |
| QA | `tools/*.ps1`, `tools/*.gd` (except `lint_frame_data.gd`), `tools/lint/`, `src/debug/`, `scenes/debug/`, `tests/{acceptance,performance,scenarios}/` |

## Contracts

All contracts of the Phase 2 plan stay valid. New:

- `HitData.juggle_weight`; `ActionData.pause_*`, `charge_levels`, `charge_skip_frames`, `is_plunge`, `absorb_*`. Meaning: comments in the classes and the interpretations below.
- `CombatActor.defence_against(event)` gives the resolver its snapshot; a shield sets `is_shielded` there when the attack comes from its front. `HitResult.guard_damage` is what the shield loses, `was_absorbed` a hit swallowed by a stance.
- Broken: `CombatActor.is_broken()`. Sever: the attacker calls `victim.begin_sever(self)`, later `victim.end_sever(self, completed)`, and emits `context.severed(attacker, victim)` when completed. The victim makes itself invulnerable and still between the calls and dies at a completed end. The attacker uses `defense.set_invulnerable()`. If either side vanishes, the other is released.
- Tokens: `context.tokens.acquire(enemy)` before a melee attack, `release()` at its end, whatever ended it.
- Soft target: `PlayerIntent.aim_direction`, filled by `PlayerInput.aim_direction_provider(move_world) -> Vector3`. Recordings contain it. Order of attack facing: lock, soft target, stick.
- Defiance reads only `CombatContext` signals and the player's public signals. It never changes damage.
- Clips: `ActionData.animation` names the clip `kael_gs_<slot>`; 60 fps, clip frame 1 = action frame 1, length = Total, in place. **`HitPathData` stays the truth for hits.** The weapon socket of the clip must follow it within 5 cm and 5 degrees during Startup end, Active and the first 8 frames of Recovery; a test proves it for every action. Player and enemies must run without `Visual`.

## Interpretations of open points

| ID | Topic | Rule for Phase 3 |
|---|---|---|
| I-20 | Charge | Heavy starts `H` at once. If it is still held when frame 20 has been played, `H` turns into the charge hold (still free to dash, guard and jump). Releasing between 20f and 44f gives level 1, from 45f level 2; it also releases by itself at 60f. The release starts `HC` at frame 21, because the hold was its first 20 frames. Power × 1.0 / × 1.6 |
| I-21 | Pause string | A Light pressed 14 to 30f after the Cancel frame of L2 gives `PL`, also when L2 has already ended and Kael stands or walks. Earlier presses give L3, later ones L1. Any other action, dash, jump or hit ends the memory |
| I-22 | Plunge | 14f startup holds the height, then Kael falls fast (28 m/s) and the Active phase lasts until landing. The last hit group strikes around him on landing, then Recovery. Falling out of the world must not hang the action |
| I-23 | Carried Charge | One dash or one jump keeps the reached level while Heavy stays held; the count does not grow meanwhile. A second one, a hit or 60f without release ends it. Release starts `HC` as soon as the cancel rules allow; in the air it waits for the ground |
| I-24 | Weapon Art | GS-WA absorbs one hit in frames 1 to 20 at 50% damage, then strikes in the last frames of Active. Unparryable attacks are absorbed too; it is not a parry and gives no Ichor |
| I-25 | Switch-in | Data, path and clip exist and are tested through the runner. No input leads to it before Phase 4 |
| I-26 | Juggle weight | Counts on airborne targets, the launcher itself included. At 100 the target falls and hits no longer hold or launch it. The weight is cleared when the enemy stands again, not on touching the ground, otherwise launch, landing, launch would be endless |
| I-27 | What "infinite" means | An enemy that never touches the ground or never gets up again. Ground strings against a standing regular enemy may keep it reacting; the simulator reports how long, with unlimited health |
| I-28 | Broken regular enemies | From 20% health, or 90f after a broken guard. A broken enemy goes on fighting at 20% health, but not while its guard is broken |
| I-29 | Sever | 75f; the victim dies on frame 45; skippable after 30f, which counts as completed. Within 3 m and 60 degrees of facing, the locked target first |
| I-30 | Off-screen | Kael's intent carries the view yaw; an enemy outside the horizontal view cone from the camera distance behind Kael starts no attack. Off-screen telegraphs of 36f then only matter for later ranged attacks |
| I-31 | After a kill | The lock moves on only to a target at most 60 degrees from the view and 12 m away, otherwise it ends. Turning takes at least 20f. Can be switched off |
| I-32 | Repeated parry (K-22) | The 20f count from the moment the window closed unused. In the narrowed window, frames 6 to 8 already guard. Guarded hits have the hitstop of the hit. L4 counts as heavy (6f), DL as light (3f) |
| I-33 | Freshness | An action counts once when it first connects or, for dodge, parry and Sever, when it succeeds. "Occurrences among the last 8 actions" uses the action id |

## External packages

Blender Tools v0.2.0 and Combat Simulator v2 are evaluated outside the project (scratch folder), each in its own environment. Their own test reports are claims, not evidence. A result may be used after it was checked against our data; no file of a package enters the repository in this phase without a decision of the owner.

## Order

Contracts (lead) → seven branches in parallel `phase-03/<name>` → review and merge: weapons, player, enemies, camera, style, animation, QA → integration, tuning, measurements, report. The playtest with other people is the owner's part and cannot be claimed.
