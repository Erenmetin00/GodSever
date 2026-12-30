# AGENTS.md — Working rules for GODSEVER

For everyone who changes this project, human or AI.

## Current state

**Phase 3 (advanced combat and animation) is built and waits for the owner's approval** ([report](PHASE_3_REPORT.md)). Start nothing of Phase 4 before that. Scope, ownership, contracts and interpretations: [docs/phases/PHASE_3_PLAN.md](docs/phases/PHASE_3_PLAN.md). Phase 2 was approved on 2026-12-29 ([report](PHASE_2_REPORT.md)). Update this section at each phase change.

## Before you start

1. Read this file, then the document that is canonical for your topic.
2. Check the phase in [docs/DEVELOPMENT_ROADMAP.md](docs/DEVELOPMENT_ROADMAP.md). Work on nothing that belongs to a later phase.
3. Check tools before relying on them.

## Which document decides

| Topic | Document |
|---|---|
| Universal combat rules, player values, inputs | `docs/COMBAT_DESIGN.md` |
| Weapons, frame data | `docs/WEAPON_DESIGN_BIBLE.md` |
| Ichor, essences, resonances | `docs/DIVINITY_SYSTEM.md` |
| Bosses, enemies | `docs/BOSS_DESIGN_BIBLE.md` |
| Story, terms | `docs/NARRATIVE_BIBLE.md` |
| Structure, economy, interface | `docs/GAME_DESIGN_DOCUMENT.md` |
| Code, folders, names, schemas | `docs/TECHNICAL_ARCHITECTURE.md` |
| Look | `docs/ART_DIRECTION.md` |
| Asset creation | `docs/ASSET_PIPELINE.md` |
| Limits | `docs/PERFORMANCE_BUDGET.md` |
| Tests | `docs/QA_TEST_STRATEGY.md` |
| Known problems, unverified features | `docs/KNOWN_ISSUES.md` |
| Phases, acceptance | `docs/DEVELOPMENT_ROADMAP.md` |

Once data exist as `.tres`, they are the truth for numbers; the tables in the documents are then the intended starting point. If documents contradict each other, report it; do not pick one silently.

## Hard rules

1. **Never invent results.** Only report what was run, with the command. Say what was not tested.
2. **Never call placeholders finished.** Use levels G0–G3 (Art Direction §8).
3. **Remove no requirement silently.** Reductions go through the decision log and need approval.
4. **No asset without a licence entry** in the same commit.
5. **No new dependency, autoload or engine version** without a decision log entry.
6. **Nothing outside this folder** is changed, apart from the agreed source folder on D:.
7. **Do not copy content** from other games: no names, movesets, designs, sounds or texts.

## Code

- GDScript with static types everywhere. Folders, names and size limits follow Technical Architecture §3–5.
- Gameplay in `_physics_process`, controlled by `CombatDirector`. Only `Motor` writes `velocity`.
- Durations in frames in data; no loose numbers in scripts.
- Never change loaded resources at runtime. No player-visible text in code.
- `HitResolver` stays pure. Combat must run without `Visual`.
- Write the test first for logic; fix bugs starting with a failing test.
- Comments explain why, not what.

## Finished means

- Tests and linters pass, and the output was seen.
- No new errors or warnings in the log.
- Tried in the game, if it can be felt or seen.
- Affected documents and the decision log are updated.
- The change does one thing.

## Version control

Short branches, `area: what changed`, `main` always playable. No secrets, no `.godot/`, no art sources. Details in Technical Architecture §13.

## Commands

Run in PowerShell 7 from the project folder. Godot must be in a path **without spaces**, otherwise the console executable fails with "error 193". Another location can be set with `GODOT_BIN`.

| Purpose | Command |
|---|---|
| Everything: lint, frame data, unit, integration, acceptance, scenarios (about 75 s; add `-MaxProcesses 4 -TimeoutSeconds 1200` next to other work) | `pwsh tools/run_tests.ps1` |
| Only some suites | `pwsh tools/run_tests.ps1 -Suites unit,acceptance` |
| Prove that the runner detects failures | `pwsh tools/run_tests.ps1 -SelfTest` |
| Release build | `pwsh tools/export_release.ps1` |
| Benchmark build | `pwsh tools/export_release.ps1 -Preset Benchmark` |
| Benchmark | `build\bench\bench.exe -- --bench=perf --out=<absolute path>` (or `--bench=crowd`, `--bench=latency`) |

Never call GUT directly to judge a result: it returns 0 when a test file does not parse. Never run benchmarks next to other work.

Debug builds: F3 values, F4 hit shapes, F5 pause, F6 one tick, F7 slow motion.
