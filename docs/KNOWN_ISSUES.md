# GODSEVER — Known issues and unverified features

Everything that did not meet its criterion, is known to be wrong, or was never tested. An entry is closed only with evidence (test, measurement, or the owner's statement), never by assumption. Closed entries stay in the list.

States: **OPEN** known problem or gap · **UNVERIFIED** built, but never tested in the way that counts · **CLOSED** with evidence.

## From Phase 1

| ID | State | What | Needed to close | Target |
|---|---|---|---|---|
| K-01 | UNVERIFIED | Click-to-photon latency (target 85 ms). Only software latency was measured: 12.3 ms on average at 60 Hz with V-Sync | High-speed camera | Phase 6 at the latest |
| K-02 | UNVERIFIED | Real gamepad. All bindings were tested with simulated events only | Someone plays with a gamepad | next build |
| K-03 | UNVERIFIED | Turkish keyboard layout, Alt+Tab in a real window | Manual check | next build |
| K-04 | UNVERIFIED | Moving platforms, mesh collision, aspect ratios wider than 16:9 | Tests when the content exists | Phase 9 |
| K-05 | UNVERIFIED | Other computers and graphics cards | External testers | Phase 6 to 15 |
| K-06 | OPEN | Camera does not widen in air combat to keep the ground shadow visible (Combat Design §12) | Implementation | Phase 3 |
| K-07 | OPEN | While locked on, Kael covers the lower part of a target straight ahead | Camera offset, or owner accepts it | Phase 3 |
| K-08 | OPEN | Camera distance can jump by up to 0.99 m when passing a thin pillar | Better anticipation | Phase 6 |
| K-09 | OPEN | Some provisional camera constants are still in scripts | Move to `camera_config.tres` | Phase 3 |
| K-10 | OPEN | Freeing a node watched by GUT during a test sometimes hung a run. Cause unproven; the runner stops it after a time limit | Cause found | — |
| K-11 | OPEN | The repository exists only on the development computer | Remote or external backup (O-04) | now |
| K-12 | OPEN | Timing windows are exact to one tick, not to ±2%: one tick is already 17% of a 6-frame window at 60 Hz | None at 60 Hz; accepted reading of the criterion | — |
| K-13 | CLOSED 2026-12-29 | Moving around is enjoyable | Owner played the build and approved Phase 1 | — |

## From Phase 2

| ID | State | What | Needed to close | Target |
|---|---|---|---|---|
| K-14 | CLOSED 2026-12-29 | Hitting the dummy feels good; attacks have weight | Owner played the build, liked the combat system for this stage and approved Phase 2 | — |
| K-15 | UNVERIFIED | 62 synthesised sounds: files checked by script, no explicit judgement of the sounds yet; the approval of Phase 2 did not mention them | Owner says something about the sounds | next build |
| K-16 | UNVERIFIED | Rumble on a real gamepad (see K-02) | Someone plays with a gamepad | next build |
| K-17 | UNVERIFIED | Look of the perfect dodge; telegraphs for colour-blind players; visuals at 120 Hz | Manual check | Phase 3 |
| K-18 | CLOSED 2026-12-29 | Greatsword string DPS measured 125.00, the Weapon Bible said 122 | The formula counted one frame too many per light. Formula, tables, linter and measurement now agree (D-47) | — |
| K-19 | OPEN | Endless juggles are possible, no juggle weight yet | Implementation | Phase 3 |
| K-20 | OPEN | Without lock or stick, attacks do not aim | Soft targeting | Phase 3 |
| K-21 | OPEN | After a kill the lock jumps to the next target and turns the camera strongly | Decide by playing | Phase 3 |
| K-22 | OPEN | Design gaps: parry frames 6-8 after a failed parry, reference point of its 20f, hitstop of guarded hits, L4 and DL | Design decision | Phase 3 |
| K-23 | OPEN | Reward per negated hit or per attack is undefined | Design decision | before Phase 4 |
| K-24 | OPEN | Frame data linter does not check fairness rule 3 nor the 36f for off-screen attacks | Linter rule | Phase 3 |
| K-25 | OPEN | The weapon path bake script overwrites hand-tuned `.tres` files | Guard in the script | Phase 3 |
| K-26 | OPEN | Creating an enemy during a fight takes 2 to 3.7 ms of its tick. Slowest tick 5.01 ms at 60 Hz (limit 5.5), 2.93 ms at 120 Hz (limit 2.75). The 12 ms once shown by the debug overlay were never explained | Pool or prepare enemies before the fight | Phase 3 |
| K-27 | CLOSED 2026-12-29 | Technical Architecture, QA strategy and README did not follow the code | Updated and compared with the code | — |
| K-28 | CLOSED 2026-12-29 | The crowd benchmark crashed in 7 of 15 runs: the room kept calling its freed Levy. The game itself never frees it | Fixed, regression test, then 20 of 20 release runs without a crash | — |
| K-29 | OPEN | Counted exactly, the Gauntlets have slightly more string stagger (25.3/s) than the Greatsword (25.0/s), against the rule that the Greatsword stays highest | Design decision, for example GA-L5 stagger 17 to 16 | before the Gauntlets are built |
