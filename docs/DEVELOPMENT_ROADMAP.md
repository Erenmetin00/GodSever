# GODSEVER — Development Roadmap

Status: Phase 0 draft for review. **Canonical for** phase order, acceptance and effort.

## 1. Rules

1. A phase ends when its definition of done is met, not on a date.
2. **Phase 6 is a mandatory gate.** Before it passes there is no content production beyond what the slice needs. The grey boxes in Phase 4 are the only exception: they test systems, contain no final art and may be thrown away.
3. Common definition of done (**DoD-C**) for every phase: all tests and linters green; no S1/S2 bugs; `main` playable; documents and decision log updated; licence register complete; phase report with real results, including what was not tested; approval by the project owner.
4. Whatever does not reach its quality level is reworked or cut by decision. It is not carried along silently.

```
0 ─► 1 ─► 2 ─► 3 ─► 4 ─► 5 ─► [6 GATE] ─► 7 ─► 8 ⇄ 9 ─► 10 ─► 11 ─► 12 ─► 13 ─► 14 ─► 15
                               └ art pilot (proposed)
```

## 2. Effort

**Unit: person-days of skilled human work. Confidence: low.** The figures are counts from these documents multiplied by assumed days per item. They are not measurements or quotes. The slice will provide the first real values.

| Area | Basis | Low | High |
|---|---|---|---|
| Animation | 670 clips × 0.5–1.0 | 335 | 670 |
| Characters, bosses, weapons | Kael 40–60; 6 weapons × 4–6; 7 bosses × 30–45; 5 × 18–28; 8 enemies × 10–15; 4 supporting × 8–12 | 476 | 719 |
| Environments | 8 kits × 30–50 | 240 | 400 |
| VFX | | 60 | 110 |
| Sound, music, voices | | 90 | 150 |
| Level and encounter design | | 160 | 260 |
| Story and cinematics | | 60 | 120 |
| Interface | | 40 | 70 |
| Programming, tools | | 200 | 320 |
| QA, balancing, optimisation | | 120 | 200 |
| **Total** | | **1,781** | **3,019** |

At 20 working days per month this is roughly **89–151 person-months, or 7–13 person-years**. AI assistance can considerably shorten programming, tools, tests and documentation, which together make up a small part. It hardly shortens final animation, sculpting and artistic approval. Consequences are in [PHASE_0_REPORT.md](../PHASE_0_REPORT.md) §8.

## 3. Proposed changes to the given order (need approval)

The phase numbers from the brief are kept. Three overlaps are recommended:

| # | Problem | Proposal |
|---|---|---|
| P1 | The slice (6) must feel great, but production animation only starts in 7 | **Art pilot** alongside Phase 6: Kael and Varkos with about 10 clips and one arena corner taken to G3 |
| P2 | Sound and effects come in 12, yet impact cannot be judged without them | Provisional **feel kit** from Phase 2: hits, trails, sparks, rumble |
| P3 | Bosses (8) before missions (9) means mechanics without a place | From mission 2 on, build boss and mission as pairs (8 ⇄ 9) |

Basic settings, remapping and saving also exist from Phases 1–3 in simple form; Phases 11 and 13 complete them.

## 4. Phases

### Phase 0 — Pre-production
- **Depends on:** —
- **Deliverables:** 18 documents.
- **Acceptance:** cross-check of numbers and references without open contradictions; every requirement of the brief is covered or visibly questioned.
- **Risks:** planning too far ahead of knowledge.
- **Tests:** automated check of tables and links; schema syntax check.
- **Done when:** the project owner has approved.

### Phase 1 — Movement and camera
- **Depends on:** approval of Phase 0; Godot in a space-free path; repository.
- **Deliverables:** project setup, headless test run, input buffer, movement, jump, dashes (movement only), camera with collision and lock-on, test room, debug overlay, measuring scenes, Blender test import.
- **Acceptance:** movement values within ±2% of Combat Design §4; camera never inside walls in the 20-point test course; reaction to input at most 1 tick; `perf_empty` at 60 FPS in a release build; 60 and 120 Hz compared, D3D12/Vulkan decided with data.
- **Risks:** R-06 latency, R-07 camera.
- **Tests:** unit tests for buffer and motor; recorded jump course; keyboard and gamepad.
- **Done when:** DoD-C, and moving around an empty room is enjoyable for 5 minutes (owner's judgement).

### Phase 2 — Core combat framework
- **Depends on:** 1.
- **Deliverables:** `ActionRunner`, clocks, hit detection, resolver, damage, poise, perfect dodge, parry, guard, Greatsword (L string, H, BH, DL, aerial string) with proxies, training dummy, 1 test enemy (Levy), feel kit, frame data linter, frame step.
- **Acceptance:** all combinations of defence and attack class tested; every window exact to the frame; same recording gives same events in 100 of 100 runs on the same machine; combat runs headless without `Visual`.
- **Risks:** R-05 complexity, R-06.
- **Tests:** table-driven unit tests; hitbox tests at 5× speed for tunnelling.
- **Done when:** DoD-C, and hitting the dummy feels good with proxies.

### Phase 3 — Advanced combat and animation
- **Depends on:** 2.
- **Deliverables:** complete Greatsword, juggling, charge, buffer priorities, cancels, soft targeting, Defiance, Sever for regular enemies, AnimationTree with G1 animations, curve and path extraction, Shieldbearer and Lancer, encounters with tokens, simple saving.
- **Acceptance:** all cancel combinations tested; no infinite combo found by the simulator; 4 of 5 internal or invited testers discover at least 3 different combos in 15 minutes.
- **Risks:** R-02, R-05.
- **Tests:** cancel matrix, juggle simulator, first small playtest.
- **Done when:** DoD-C, and frame data and clips agree for all actions.

### Phase 4 — Weapons and essences
- **Depends on:** 3.
- **Deliverables:** Twin Blades complete; weapon switching; Ichor; Wrath and Flash complete; resonance system with Vanguard; Curse Release; **grey-box versions** (G0/G1, no polish) of the other 4 weapons and 4 essences, to test the system on paper assumptions.
- **Acceptance:** Greatsword and Twin Blades inside 100–125 string DPS; derived hits cannot loop; adding a test essence needs no change to existing classes.
- **Risks:** R-04 balance, R-05.
- **Tests:** simulation of all 15 resonances; balance report.
- **Done when:** DoD-C. Grey boxes are marked as such everywhere.

### Phase 5 — Enemy and boss architecture
- **Depends on:** 4.
- **Deliverables:** boss framework, phase control, selector, telegraphs, Resolve, Broken, boss Sever, fairness linter, phase jump, a **test boss** from pure data plus a second one with a different mechanic module.
- **Acceptance:** both test bosses share the framework and nothing in it knows them by name; 100 automated fights without a hang; fairness rules enforced.
- **Risks:** R-03 sameness.
- **Tests:** selector statistics over 1,000 decisions; phase changes during every state.
- **Done when:** DoD-C.

### Phase 6 — Vertical slice (**gate**)
- **Depends on:** 5.
- **Deliverables:** shortened Mission 1 (15–20 minutes): introduction, 4 encounters, 1 traversal section, shrine, complete Varkos fight; Greatsword and Twin Blades; Wrath and Flash (Flash is provided for testing, the final game grants it after Lumeria); interface, sound, music for one fight; key accessibility options; art pilot, if P1 is approved.
- **Acceptance (all required):**

| # | Criterion | Measure |
|---|---|---|
| G1 | Combat is satisfying | median ≥ 5.5 of 7 from at least 8 external testers |
| G2 | People want more | ≥ 6 of 8 play Varkos again or ask to continue, unprompted |
| G3 | Fair | ≥ 80% of deaths are explained correctly |
| G4 | Depth | ≥ 5 of 8 use switching and an essence in the same combo by the end |
| G5 | Difficulty | median 3–8 attempts at Varkos |
| G6 | Technology | performance budget kept at the slice's quality level in a release build; no S1/S2 |
| G7 | **Production is affordable** | measured days per clip, boss and room, projected over the whole game, fit the available people and money |

- **Outcome:** *Go*; *Rework* (at most two rounds, each with a stated hypothesis); *Reduce* (ladder in §5); *Stop*.
- **Risks:** R-01, R-02, R-03.
- **Tests:** playtest protocol, performance, endurance run of 1 hour.
- **Done when:** a written gate decision with raw data exists.

### Phase 7 — Production characters and animation
- **Depends on:** *Go* in 6; animation source decided (O-03).
- **Deliverables:** Kael at G3 with 3 Humanity stages; Varkos at G3; final rigs; exporter with checks; Greatsword and Twin Blades fully animated; asset linter; benchmark.
- **Acceptance:** frame data unchanged compared with the slice, or changed by decision; budgets kept; blind comparison with the slice prefers the new version.
- **Risks:** R-02, R-08 pipeline.
- **Tests:** deformation test poses, clip lengths, performance with 9 figures.
- **Done when:** DoD-C, and a new figure passes through the pipeline without programmer help.

### Phase 8 — Remaining bosses
- **Depends on:** 7. Runs paired with 9 if P3 is approved.
- **Deliverables:** 6 major and 5 secondary bosses, the 4 remaining weapons and essences at final quality, remaining enemies. Order by mission.
- **Acceptance:** definition of done per boss (Boss Bible §13) and weapon (Weapon Bible §10).
- **Risks:** R-01, R-02, R-03.
- **Tests:** playtest per boss; all three builds against every boss.
- **Done when:** DoD-C for each boss separately. A boss is finished before the next but one begins.

### Phase 9 — Missions and environments
- **Depends on:** 7; the related bosses from 8.
- **Deliverables:** 7 missions and 8 environment kits (including the Sanctuary), encounters, secrets, shrines, environmental storytelling.
- **Acceptance:** each mission within ±20% of its target length; nobody lost for longer than 2 minutes; performance per mission.
- **Risks:** R-01, R-09 environments.
- **Tests:** G0 playtests before any art; falls, checkpoints, leaving the level.
- **Done when:** DoD-C; the game can be played from start to end.

### Phase 10 — Narrative and cinematics
- **Depends on:** 9 (rough versions of all missions).
- **Deliverables:** 35–45 minutes of cinematics, conversations, lore, both endings, voices according to O-05, localisation run.
- **Acceptance:** at least 6 of 8 testers can retell the core of the story and the reason for the final choice; everything can be paused and skipped.
- **Risks:** R-10.
- **Tests:** every conversation state; text length in all languages.
- **Done when:** DoD-C; text freeze.

### Phase 11 — Progression and Sanctuary
- **Depends on:** 8, 9, 10.
- **Deliverables:** finished hub, forge, mastery, ranks, relics, Offerings, trials, boss replay, complete saving.
- **Acceptance:** weapon level 5 before Mission 7 without grinding; best build ≤ 1.35× the median; saves from Phase 6 can be migrated.
- **Risks:** R-04, R-11 saves.
- **Tests:** economy simulation over 3 play styles; damaged and old saves.
- **Done when:** DoD-C.

### Phase 12 — VFX and audio
- **Depends on:** 8, 9.
- **Deliverables:** final effects, complete sound, music with stems, mix, reduced modes.
- **Acceptance:** telegraphs heard and seen in all fights (test with sound only and picture only); VFX budget kept; flashes ≤ 3 per second.
- **Risks:** R-12 readability.
- **Tests:** `perf_vfx`; colour-blind simulation; three output devices.
- **Done when:** DoD-C.

### Phase 13 — Interface, accessibility, settings
- **Depends on:** 11, 12.
- **Deliverables:** all menus, all options in GDD §9, presets, remapping, languages.
- **Acceptance:** everything operable with gamepad alone and keyboard alone; every option works immediately or states otherwise; text ≥ 24 px at 1080p.
- **Risks:** retrofitting. Avoided by foundations in Phases 1–3.
- **Tests:** checklist per option; at least 2 testers who depend on such options.
- **Done when:** DoD-C.

### Phase 14 — Additional modes
- **Depends on:** 11, 13.
- **Deliverables:** Boss Rush, New Game+, 12 Ordeals; endless arena optional.
- **Acceptance:** no new animations or enemies; completable with every weapon.
- **Risks:** time drain. First phase to be shortened.
- **Tests:** complete run of each mode.
- **Done when:** DoD-C.

### Phase 15 — QA, optimisation, release candidate
- **Depends on:** all.
- **Deliverables:** release candidate, tested on foreign hardware, credits and licences, store material.
- **Acceptance:** release criteria in QA §10.
- **Risks:** R-13 hardware, R-14 names.
- **Tests:** full regression, 5 complete playthroughs, 2 hours endurance.
- **Done when:** no open S1/S2 bugs and written release approval.

## 5. Reduction ladder

**Nothing here has been cut.** If the gate shows that the full scope is not affordable, this is the recommended order. Every step needs a decision by the owner.

| Step | Reduction | Saves | What it costs the game |
|---|---|---|---|
| 1 | Endless arena, then Ordeals | small | little |
| 2 | 8 environment kits → 5, with variations | large | variety |
| 3 | Khoum becomes humanoid | medium | one distinctive figure |
| 4 | Secondary bosses 5 → 3 | large | rhythm of missions 3–6 |
| 5 | Weapons 6 → 4 at release | large | build variety |
| 6 | Release as Act I plus II, or episodes | very large | complete story at launch |

The number of major bosses is cut last. They are the game.
