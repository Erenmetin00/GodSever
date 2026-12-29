# GODSEVER — Phase 0 Report

Date: 2026-12-29. State: **documents complete, waiting for approval. No game code, project or asset has been created.**

## 1. Executive summary

- The design is coherent and specified deeply enough to start Phase 1. The combat system, two slice weapons, the first boss and the architecture are described to implementation level. Later bosses stay at concept depth on purpose.
- The design can be built in Godot 4.7.2, and the available computer is exactly the target machine. No technical blocker was found, but nothing has been tested in a running game.
- **The full scope is not realistic for one person.** A rough estimate gives 7–13 person-years, driven by about 670 animations and the 3D art, not by programming.
- **Recommendation:** approve Phase 1 and work toward the slice (Phase 6). Decide the size of the full game only there, with measured effort.

## 2. Created files (18)

| File | Content |
|---|---|
| [README.md](README.md) | Entry point and setup |
| [AGENTS.md](AGENTS.md) | Working rules, which document decides what |
| [PHASE_0_REPORT.md](PHASE_0_REPORT.md) | This report |
| [docs/GAME_DESIGN_DOCUMENT.md](docs/GAME_DESIGN_DOCUMENT.md) | Overview, missions, Sanctuary, economy, accessibility |
| [docs/COMBAT_DESIGN.md](docs/COMBAT_DESIGN.md) | Inputs, cancels, defence, damage, style, Curse Release |
| [docs/WEAPON_DESIGN_BIBLE.md](docs/WEAPON_DESIGN_BIBLE.md) | 6 weapons, 98 actions with frame data |
| [docs/DIVINITY_SYSTEM.md](docs/DIVINITY_SYSTEM.md) | 6 essences, 15 resonances, Devour/Temper |
| [docs/BOSS_DESIGN_BIBLE.md](docs/BOSS_DESIGN_BIBLE.md) | 7 major and 5 secondary bosses, 8 enemy types |
| [docs/NARRATIVE_BIBLE.md](docs/NARRATIVE_BIBLE.md) | Story, characters, two endings (spoilers) |
| [docs/TECHNICAL_ARCHITECTURE.md](docs/TECHNICAL_ARCHITECTURE.md) | Structure, tick order, schemas, contracts |
| [docs/PERFORMANCE_BUDGET.md](docs/PERFORMANCE_BUDGET.md) | Limits for time, memory and content |
| [docs/QA_TEST_STRATEGY.md](docs/QA_TEST_STRATEGY.md) | Tests, linters, playtests |
| [docs/ART_DIRECTION.md](docs/ART_DIRECTION.md) | Look, colours, quality levels |
| [docs/ASSET_PIPELINE.md](docs/ASSET_PIPELINE.md) | Production, rigs, animation, who can make what |
| [docs/DEVELOPMENT_ROADMAP.md](docs/DEVELOPMENT_ROADMAP.md) | 16 phases, effort, gate, reduction ladder |
| [docs/RISK_REGISTER.md](docs/RISK_REGISTER.md) | 20 risks |
| [docs/ASSET_LICENSE_REGISTER.md](docs/ASSET_LICENSE_REGISTER.md) | Rules and register, currently empty |
| [docs/DECISION_LOG.md](docs/DECISION_LOG.md) | 25 decisions, 8 assumptions, 10 open questions |

## 3. Design decisions

Final once you approve. The full list is in the decision log; these shape the game most:

| Topic | Decision |
|---|---|
| No stamina | The third dash in quick succession has no invulnerability. Movement is never blocked. |
| Style ranking | Gives resources and grades, never damage |
| Combinations | 15 essence pairs from 6 general operations instead of 15 special scripts |
| Weapons | 98 actions at launch (16–17 each), one shared upgrade level |
| Technology | GDScript, Jolt, 60 Hz; logic leads and animation follows; hit detection by shape queries |
| Endings | Severance and Succession, both open to everyone |

### 3.1 Where I question the brief

Nothing has been removed. These points were adapted, with reasons:

| Brief | Problem | Solution |
|---|---|---|
| Every essence threatens humanity | Would punish players for using the best mechanic | The cost lies in a choice after each god, not in use |
| 7 bosses, 6 essences | One boss gives none | Aetherion's reward is the ending |
| Gravity manipulation | Rotating the world breaks camera and controls and causes nausea | Zones with different gravity, "up" stays fixed |
| Time manipulation | Slowing the whole game ruins control feel | Each figure has its own clock |
| Goddess of Memory | Inverted controls or hidden interface are unfair | She copies the player's most used attacks |
| Slice before production animation | The slice must feel great without good animations | Small art pilot in parallel (O-02) |
| VFX and audio in Phase 12 | Impact cannot be judged without them | Provisional effects from Phase 2 (O-02) |

## 4. Outstanding decisions

| ID | Question | My recommendation | Needed |
|---|---|---|---|
| **O-01** | Who works on it, with what money and time? | Assumed: one person plus AI. Please correct this if wrong. | now, at the latest Phase 6 |
| **O-02** | Approve the three overlaps in the roadmap? | Yes | Phase 2 |
| **O-03** | Where do animations come from? | Licensed base plus an experienced animator for attacks | Phase 6 |

Seven smaller ones (O-04 to O-10) are in the [decision log](docs/DECISION_LOG.md) §3. None blocks Phase 1.

## 5. Technical risks

| Risk | Reason | Test |
|---|---|---|
| Input feels late | 60 Hz with interpolation can trail by one tick. **120 Hz is not a free way out:** it halves the CPU time per tick to 2.75 ms. | Phases 1–2 |
| Camera | Large bosses, corners, air combat | Phase 1 test course |
| Blender 5.3 → Godot | Not tested | Phase 1 |
| Complexity of the combat code | Many systems meet in one hit | Pure resolver, headless tests |
| Only one test machine, AMD only | NVIDIA, Intel and weaker machines unknown | External testers from the slice on |

**Findings on this computer:**

1. The Godot console executable **does not start from a path containing spaces**, and the user folder contains one. The normal executable works. Solution: a space-free folder such as `D:\Tools\Godot\4.7.2\`.
2. Only export templates for 4.3 are installed; 4.7.2 is needed for builds.
3. C: has 26 GB free, D: 577 GB. Art sources and builds belong on D:.
4. The project folder is not yet a Git repository. Git and LFS are installed.

## 6. Art and animation risks

- **About 670 animations** decide quality and cost. Even at half a day each, that is 335 working days.
- **Characters and bosses need artistic work.** Programs and AI can produce proxies, tools and simple architecture, but not finished figures or convincing combat animation. Generated geometry is always treated as a placeholder in this project.
- **Semi-realistic is the most expensive style for a small team.** Masked gods, few skeleton types and reduced cloth lower the cost without solving the problem.
- **Eight worlds** cost an estimated 240–400 days. Step 2 of the reduction ladder starts there.

## 7. Consistency audit

**What was checked by script:** action count and string DPS of all weapons; cancel frames; boss health against its formula; telegraphs and damage of all listed boss attacks against the fairness limits; completeness of the 15 resonance pairs; totals of effort, missions and performance budget; risk scores; IDs, links and section references.

**What was checked with Godot 4.7.2:** the 10 documented resource and contract classes were parsed without errors in a temporary project (with stubs for types not yet specified). The engine classes named in the documents exist in this version.

**Found and corrected:**

| Contradiction | Correction |
|---|---|
| Gauntlets caused more stagger (31.5/s) than the Greatsword (24.4/s), whose role that is | Lowered to 24.0/s |
| One jump-cancel rule contradicted the cancel table | Rule rewritten |
| Secondary boss health did not match the fight length | Aligned; Resolve added |
| 120 Hz was named as an easy fallback but breaks the CPU budget | Condition and calculation added |
| Three test builds need parts that only unlock late | Test through boss replay |
| GDD promised the powers of seven gods | Corrected to six |

**Limits of this audit:** I wrote and checked the documents myself; it was not an independent review by another person. The numbers fit together, which does **not** prove that they are fun. No balance, performance or effort value has been measured. Names have not been checked for trademarks.

## 8. Scope feasibility

| Scenario | Assessment |
|---|---|
| Full scope, one person with AI | **Not realistic.** 7–13 person-years, and AI shortens mainly the smaller part (code, tools, tests, texts). |
| Full scope, small experienced team with budget | Possible, still a multi-year project |
| Slice of 15–20 minutes, one person plus targeted help with animation | **Realistic and the right next goal** |
| Reduced release along the ladder | Plausible; can only be judged after the slice |

The estimate is rough: counts from the design multiplied by assumed days ([Roadmap](docs/DEVELOPMENT_ROADMAP.md) §2). Its order of magnitude is more reliable than its exact value.

The quality of combat can be proven with **one** boss. If it does not convince there, twelve bosses will not help. If it does, the slice is also the best basis for finding players, collaborators or funding.

## 9. Recommended vertical slice

| Included | Not included |
|---|---|
| 15–20 minutes of Mission 1 | Sanctuary, upgrades |
| Varkos with 3 phases and 11 attacks | Other bosses |
| Greatsword and Twin Blades, complete | Other weapons (grey box only) |
| Wrath and Flash, one resonance (Vanguard) | Other essences (grey box only) |
| Levy, Shieldbearer, Lancer | Other enemies |
| Defiance, Sever, Curse Release | Devour/Temper |
| Key accessibility, keyboard and gamepad | Cinematics, voices |

Flash is provided early in the slice because switching essences cannot be tested with one alone.

**Gate:** seven criteria in Roadmap §4, Phase 6. The most important: at least 8 external testers rate combat with a median of 5.5 of 7 or better, and the measured effort fits the available people and money.

## 10. Plan for Phase 1

| # | Step | Result |
|---|---|---|
| 1 | Godot in a space-free path, 4.7.2 export templates, Git repository with LFS | Reproducible setup |
| 2 | Project with fixed settings, folders, GUT, one headless test command | First green test run |
| 3 | `CombatClock`, `InputBuffer` with tests | Exact, tested input |
| 4 | `Motor`: running, jumping, double jump, dashes | Values from Combat Design §4 |
| 5 | Camera, collision, targeting and lock-on | Test course with 20 points |
| 6 | Debug overlay, frame step, input recording | Tools for Phase 2 |
| 7 | Measurements: latency, 60/120 Hz, D3D12/Vulkan, release build | Data for O-08 and O-10 |
| 8 | Blender test figure with skeleton and animation | Pipeline confirmed or problem known |
| 9 | Play, tune, report | Phase 1 report |

Not in Phase 1: attacks, enemies, final art. Dashes are movement only; their invulnerability follows in Phase 2.

**Needed from you:** permission to download the export templates and GUT, and to create a folder on D:. A gamepad is needed for testing; whether one exists was not checked.

## 11. Acceptance criteria

### Phase 0

| Criterion | State |
|---|---|
| All 18 files exist | met |
| Every topic in the brief is covered or openly questioned | met, by my own review |
| Tables, references and schemas pass the checks in §7 | met |
| Environment inspected | met |
| No Phase 1 code | met |
| **Approval by the project owner** | **open** |

### Phase 1

1. Movement values deviate at most 2% from the design.
2. The game reacts to input within 1 tick at most.
3. The camera never enters a wall in the 20-point course.
4. All unit tests pass in a single headless command.
5. The empty arena keeps 60 FPS at 1080p in a release build.
6. Latency measured, 60 and 120 Hz compared, renderer decided.
7. Blender test figure appears with the correct size, direction and animation.
8. Keyboard/mouse and gamepad both work completely.
9. You enjoy just moving around for five minutes.
