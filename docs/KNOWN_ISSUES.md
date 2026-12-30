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
| K-06 | CLOSED 2026-12-30 | Camera does not widen in air combat to keep the ground shadow visible (Combat Design §12) | Built and measured: shadow stays in the picture from the first air attack on, except the first 0.3 to 0.6 s of a high rise. Whether it feels good is part of K-30 | — |
| K-07 | OPEN | While locked on, Kael covers the target. Open ground is solved: 55% covered before, 0% now at 3 m (measured with capsules). **In a corridor 2 m wide it is as before** | Wider corridors, a see-through Kael, or owner accepts it | Phase 5 |
| K-08 | OPEN | Camera distance can jump by up to 0.99 m when passing a thin pillar | Better anticipation | Phase 6 |
| K-09 | CLOSED 2026-12-30 | Some provisional camera constants were still in scripts | Feel values are in `camera_config.tres`, technical limits stay in the scripts | — |
| K-10 | OPEN | Freeing a node watched by GUT during a test sometimes hung a run. Cause unproven; the runner stops it after a time limit | Cause found | — |
| K-11 | CLOSED 2026-12-30 | The repository existed only on the development computer | Published to GitHub, `main` and the working branch | — |
| K-12 | OPEN | Timing windows are exact to one tick, not to ±2%: one tick is already 17% of a 6-frame window at 60 Hz | None at 60 Hz; accepted reading of the criterion | — |
| K-13 | CLOSED 2026-12-29 | Moving around is enjoyable | Owner played the build and approved Phase 1 | — |

## From Phase 2

| ID | State | What | Needed to close | Target |
|---|---|---|---|---|
| K-14 | CLOSED 2026-12-29 | Hitting the dummy feels good; attacks have weight | Owner played the build, liked the combat system for this stage and approved Phase 2 | — |
| K-15 | UNVERIFIED | 82 synthesised sounds: files checked by script, **nobody has judged them by ear** | Owner says something about the sounds | next build |
| K-16 | UNVERIFIED | Rumble on a real gamepad (see K-02) | Someone plays with a gamepad | next build |
| K-17 | UNVERIFIED | Telegraphs for colour-blind players: simulated for three kinds, lowest edge contrast 3.4:1, but no colour-blind person has seen them. Perfect dodge got a new, open bow; only still pictures were looked at | A colour-blind person looks; owner judges the dodge | next build |
| K-18 | CLOSED 2026-12-29 | Greatsword string DPS measured 125.00, the Weapon Bible said 122 | The formula counted one frame too many per light. Formula, tables, linter and measurement now agree (D-47) | — |
| K-19 | CLOSED 2026-12-30 | Endless juggles were possible | Juggle weight built. The search then found nine endless loops; after D-61 all break at 60 and 120 Hz, and the deep search (638256 moves) finds none. Its limits are K-36 | — |
| K-20 | CLOSED 2026-12-30 | Without lock or stick, attacks did not aim | Soft targeting built; tests with the real player. Feel is part of K-30 | — |
| K-21 | CLOSED 2026-12-30 | After a kill the lock jumped to the next target and turned the camera strongly | Limits 60° and 12 m, turn of 28f, can be switched off (I-31). Feel is part of K-30 | — |
| K-22 | CLOSED 2026-12-30 | Design gaps of the repeated parry, hitstop of guarded hits, L4 and DL | Decided in D-50, provisional until played | — |
| K-23 | CLOSED 2026-12-30 | Reward per negated hit or per attack was undefined | Per attack (D-51) | — |
| K-24 | OPEN | Fairness rule 3 is checked now. The 36f for off-screen attacks are not: no attack can start off-screen yet, and no field says so | A field in `EnemyAttackData` with the first ranged enemy | Phase 5 |
| K-25 | CLOSED 2026-12-30 | The weapon path bake script overwrote hand-tuned `.tres` files | It only compares unless slots are named | — |
| K-26 | CLOSED 2026-12-30 | Creating an enemy during a fight took 2 to 3.7 ms of its tick | Encounters take enemies from a pool: at most 0.17 ms. Creating one now costs at most 0.83 ms. Slowest tick 3.38 ms at 60 Hz (limit 5.5), 2.72 ms at 120 Hz (limit 2.75), release build. The unexplained 12 ms are K-38 | — |
| K-27 | CLOSED 2026-12-29 | Technical Architecture, QA strategy and README did not follow the code | Updated and compared with the code | — |
| K-28 | CLOSED 2026-12-29 | The crowd benchmark crashed in 7 of 15 runs: the room kept calling its freed Levy. The game itself never frees it | Fixed, regression test, then 20 of 20 release runs without a crash | — |
| K-29 | OPEN | Counted exactly, the Gauntlets have slightly more string stagger (25.3/s) than the Greatsword (25.0/s), against the rule that the Greatsword stays highest | Design decision, for example GA-L5 stagger 17 to 16 | before the Gauntlets are built |

## From Phase 3

| ID | State | What | Needed to close | Target |
|---|---|---|---|---|
| K-30 | UNVERIFIED | Everything new in Phase 3 was played by nobody: charge, plunge, Breach, weapon art, Sever, Shieldbearer, Lancer, encounters, soft targeting, camera changes, Defiance, animated Kael. All its numbers are first guesses | Owner plays the build | next build |
| K-31 | UNVERIFIED | Acceptance: 4 of 5 testers find at least 3 combos in 15 minutes. The game logs combos by itself in debug builds | Playtest with 5 people, see `docs/phases/phase_3/playtest_kit.md` | before Phase 4 |
| K-32 | OPEN | Heavy while running forward without a lock gives Breach (TH) instead of Cleave, and a charge cannot start there. This follows the design, but changes what the owner approved in Phase 2 | Owner decides | next build |
| K-33 | OPEN | Kael has no clips for launch (uses knockdown), guarded hit, wall impact, turning on the spot, stopping, strafing and walking backwards. Model and clips are G1 blocking | Clips | Phase 7 |
| K-34 | OPEN | Weapons whose heavy has less than 20f startup cannot charge under the present rule | Design decision | Phase 4 |
| K-35 | OPEN | The display of Defiance is English only and was looked at only at 1920x1080; on bright backgrounds only the outline carries the text | Second language, other sizes | Phase 5 |
| K-36 | UNVERIFIED | The juggle search is not a proof. Beyond 3 to 4 moves it follows 400 moments per layer. Not searched: 120 Hz, guard, parry, Sever, feints, free steering, groups, other distances and rhythms ([report](phases/phase_3/qa.md)) | Repeat `tools/search_juggles.ps1` after changes to moves or enemies; watch for loops in playtests | Phase 4 |
| K-37 | CLOSED 2026-12-30 | Duration of the whole test suite after Phase 3 was unknown | 75 s on a free computer, all green | — |
| K-38 | UNVERIFIED | The debug overlay once showed a tick of 12 ms (Phase 2, from K-26). It was never explained; no benchmark of the release build has shown it since | Seen again, or a long session without it | Phase 6 |
| K-39 | OPEN | One of 7 crowd benchmark runs ended with "2 ObjectDB instances leaked, 1 resource still in use". It happens only when the program closes; cause not searched | Run with `--verbose` and fix | Phase 4 |
