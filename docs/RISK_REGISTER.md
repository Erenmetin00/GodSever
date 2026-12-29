# GODSEVER — Risk Register

Status: Phase 0 draft for review. Reviewed at the end of each phase. P = probability, I = impact (1–5), score = P × I. The scores are judgements.

| ID | Risk | P | I | Score | Early sign | Prevention | If it happens |
|---|---|---|---|---|---|---|---|
| R-01 | **Scope exceeds people and money** (7–13 person-years) | 5 | 5 | 25 | Slice takes longer than expected; no team | Gate criterion G7, pairs of boss and mission, no content before the gate | Reduction ladder, Roadmap §5 |
| R-02 | **Animation: about 670 clips**, quality decides feel | 5 | 5 | 25 | More than 1 day per clip | Decide source early (O-03); 4 rig classes; retargeting; masked gods; test timing before polish | Fewer actions, reuse, step 4 or 5 of the ladder |
| R-03 | Bosses feel the same | 3 | 5 | 15 | Same tactics win everywhere | One bespoke module each, difference test, two test bosses in Phase 5 | Redesign the mechanic, not the numbers |
| R-04 | Balance of 6 weapons × 6 essences × variants | 4 | 3 | 12 | One build dominates | Bonus cap, general rules, automatic comparison | Weaken outliers; adjust data only |
| R-05 | Combat code becomes tangled | 3 | 5 | 15 | New action needs changes to old ones | Contracts, size limits, pure resolver, headless rule | Stop content, refactor behind tests |
| R-06 | Input feels late (60 Hz, interpolation) | 3 | 5 | 15 | Over 85 ms measured | Measurement in Phase 1 | Steps in Performance §7; 120 Hz halves the CPU time per tick |
| R-07 | Camera fails with large bosses, corners, air combat | 4 | 4 | 16 | Deaths blamed on the camera | Boss ≤ 4.2 m, open arenas, separate camera collision | Adapt arenas before the camera |
| R-08 | Blender → Godot loses or bends data | 3 | 4 | 12 | Test figure wrong | Test in Phase 1, `.glb`, export checks | Intermediate step or other settings |
| R-09 | Eight detailed worlds are too expensive | 4 | 4 | 16 | More than 50 days per kit | Trim sheets, G0 first, light as variation | Step 2 of the ladder |
| R-10 | Cinematics consume the schedule | 3 | 3 | 9 | More than 1 day per 15 s | Gameplay rigs, masks, short scenes | Staged stills or in-game dialogue |
| R-11 | Lost or damaged saves | 2 | 5 | 10 | Error in migration test | Atomic writing, backup, migrations | Restore backup, hotfix |
| R-12 | Effects hide danger | 4 | 4 | 16 | Testers do not see telegraphs | Reserved colours, brightness limits, greyscale test | Lower player effects |
| R-13 | Only one test machine, AMD only | 5 | 3 | 15 | Reports from other machines | External testers from the slice on | Reduce settings, fix by vendor |
| R-14 | Title or names already protected | 3 | 4 | 12 | Search results | Professional check before anything is public | Rename; use keys, not literal names |
| R-15 | Data loss: no repository, no second backup | 3 | 5 | 15 | — | Repository at start of Phase 1, external backup | Restore |
| R-16 | Engine bugs or changes | 3 | 3 | 9 | Error after update | Pinned version, update policy | Workaround, stay on version |
| R-17 | Weapons and gods resemble known games too closely | 3 | 4 | 12 | Testers name one specific game | Own rules and terms; originality review per boss | Redesign |
| R-18 | Burnout; long project with few people | 4 | 5 | 20 | Slipping phases, long gaps | Playable result per phase, real stopping points | Pause, reduce |
| R-19 | Overplanning: documents instead of a game | 3 | 3 | 9 | Documents change more than builds | Later bosses only as concept, correct after each phase | Freeze documents, build |
| R-20 | Quality dependent on AI-written code nobody understands | 3 | 4 | 12 | Owner cannot explain a system | Small scripts, tests, walk-through per phase | Simplify |

## The five that matter now

**R-01 and R-02** decide whether the game in the brief can exist. They are not technical problems and cannot be solved in code. They need two answers from the owner: who works on it, and where the animations come from.

**R-18** follows from them.

**R-07 and R-12** are typical for the genre and can be tested cheaply and early. That is why Phase 1 and the slice test them explicitly. R-09 has the same score but only becomes relevant after the gate.
