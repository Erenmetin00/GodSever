# GODSEVER

A third-person stylish action game about stealing the powers of gods and using them against heaven. Single-player, Windows, Godot 4.7.2.

> **Status: Phase 2 (core combat) approved, Phase 3 (advanced combat) built, waiting for approval.** Playable: a grey test room with the whole greatsword, guard, parry, dodge and Sever against dummies, three kinds of enemies and three encounters. An animated blocking figure stands in for Kael. Characters, effects and sounds are placeholders.

## Start here

1. [PHASE_3_REPORT.md](PHASE_3_REPORT.md) — draft of the current phase (Turkish); [PHASE_2_REPORT.md](PHASE_2_REPORT.md) — core combat; [PHASE_1_REPORT.md](PHASE_1_REPORT.md) — movement and camera; [PHASE_0_REPORT.md](PHASE_0_REPORT.md) — design summary and risks
2. [docs/GAME_DESIGN_DOCUMENT.md](docs/GAME_DESIGN_DOCUMENT.md) — the game at a glance
3. [docs/COMBAT_DESIGN.md](docs/COMBAT_DESIGN.md) — the core of the game
4. [AGENTS.md](AGENTS.md) — rules for working on the project

## Documents

| Design | Production |
|---|---|
| [Game design](docs/GAME_DESIGN_DOCUMENT.md) | [Technical architecture](docs/TECHNICAL_ARCHITECTURE.md) |
| [Combat](docs/COMBAT_DESIGN.md) | [Roadmap](docs/DEVELOPMENT_ROADMAP.md) |
| [Weapons](docs/WEAPON_DESIGN_BIBLE.md) | [Asset pipeline](docs/ASSET_PIPELINE.md) |
| [Divinity system](docs/DIVINITY_SYSTEM.md) | [Performance budget](docs/PERFORMANCE_BUDGET.md) |
| [Bosses](docs/BOSS_DESIGN_BIBLE.md) | [QA and tests](docs/QA_TEST_STRATEGY.md) |
| [Narrative](docs/NARRATIVE_BIBLE.md) (spoilers) | [Risks](docs/RISK_REGISTER.md) |
| [Art direction](docs/ART_DIRECTION.md) | [Decisions](docs/DECISION_LOG.md) |
| | [Licences](docs/ASSET_LICENSE_REGISTER.md) |
| | [Known issues](docs/KNOWN_ISSUES.md) |

## Setup

Needed (commands are in [AGENTS.md](AGENTS.md)):

- Godot 4.7.2 (standard build) in a path **without spaces**, for example `D:\Tools\Godot\4.7.2\`. The console executable does not start otherwise.
- Export templates for exactly 4.7.2.
- Git with Git LFS. Blender 5.3 only for work on assets.

## Rights

No licence has been granted for this project; all rights reserved by the project owner. Third-party material is listed in the [licence register](docs/ASSET_LICENSE_REGISTER.md); currently only the test framework GUT, which is not shipped.
