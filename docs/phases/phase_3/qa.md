# Phase 3 report: QA

Branch `phase-03/qa`. Everything here judges the game from the documents, with the real player, weapon and enemies unless a line says otherwise.

## What exists

| Topic | Where |
|---|---|
| Cancel matrix: every slot, every target, both rates, 38514 cells | `tests/acceptance/cancels/`, `support/cancels/` |
| Juggle search, quick and deep | `tests/acceptance/juggles/`, `support/juggles/`, `tools/search_juggles.ps1` |
| Known endless loops, 9 lines at 60 and 120 Hz | `tests/acceptance/juggle_loops/` |
| Juggle weight, a striker that launches whenever it can | `tests/acceptance/juggle_rule/` |
| Sever, shield and guard value, tokens, Defiance, soft targeting, saving, encounters | `tests/acceptance/phase_3/` |
| Duel and mixed fight, 100 replays each in 4 processes | `tests/scenarios/` |
| Proofs that these tests can fail | `tests/acceptance/{proofs,combat_proofs,juggle_proofs,scenario_proofs}/` |
| Crowd benchmark `--fight=crowd|levies|encounter` (run later by the lead, results in `PHASE_3_REPORT.md` 5) | `tests/performance/crowd_fight.gd`, `crowd_census.gd` |
| Playtest kit in Turkish (**not played**) | `docs/phases/phase_3/playtest_kit.md` |

## How to run

| Purpose | Command |
|---|---|
| Everything | `pwsh tools/run_tests.ps1` |
| Next to other work | `pwsh tools/run_tests.ps1 -MaxProcesses 4 -TimeoutSeconds 300` |
| Does the runner notice failures | `pwsh tools/run_tests.ps1 -SelfTest` |
| Deep juggle search | `pwsh tools/search_juggles.ps1 -Processes 4` |

Folders of `tests/acceptance` and `tests/integration` run in a process each. `cancels` (3), `juggles` (4, deep 8) and `juggle_loops` (3) are split further; the runner adds up their `COVERAGE` lines and is red if a case is missing. After a merge do not use `-SkipImport`: new classes are unknown until the import.

## The endless loops

Found by the deep search **before** D-61. Real inputs, each move on its first legal frame, start distance 1.7 m, enemy locked, unlimited enemy health, wall 2.6 m behind the enemy. Letters: L light, H heavy, T heavy toward, B launcher (heavy back), J jump, D dash, A weapon art, 1 / 2 charge level 1 / 2, `.` wait 8f.

| Enemy | Wall | Opening, then the circle | 60 Hz: circles, frames | 120 Hz |
|---|---|---|---|---|
| Levy | no | B, (B2A) | 12, 1924f | 12, 1918f |
| Levy | no | B, (B1A) | 14, 1906f | 14, 1899f |
| Levy | no | B2, (B1AB1) | 8, 2049f | 8, 2035f |
| Levy | yes | B1BHHB2BHAL, (B2BHAL) | 7, 1904f | broke after 107f |
| Lancer | no / yes | BB1J, (HJJ.) | 27, 1833f | broke after 253f |
| Shieldbearer | no | 1HB1ABTL1ABLT1AB, (TL1AB) | 10, 1870f | broke at once |
| Shieldbearer | yes | 1HB1AB, (TL1AB) | 10, 1885f | broke at once |
| Shieldbearer | yes | 1HBTHB2AB, (HHBLB2AB) | 6, 2004f | broke after 154f |

They were stopped after 1800f, not because they ended. In every loop that went on, the enemy started 0 attacks and was never free for a whole frame (at 120 Hz at most 0.5f).

**One cause for all of them.** Traces of the state changes show in every circle `get_up > idle > circle > launched` (or `> knockdown`) within one tick: the weight was cleared in the first free tick, and a hit of that same tick took the enemy again with weight 0. No second hole was found in the traces. The plunge loop of the Lancer is the same cause. That "broke at 120 Hz" is only timing: the moves were found at 60 Hz.

**After D-61** (weight clears after 30f of standing freely) all 18 cases break.

## What the deep search can and cannot say

`pwsh tools/search_juggles.ps1 -Processes 4` on `99508f5` (D-61 included): exit 0, 6130 s on a heavily slowed computer. **No endless combo in any of the 6 judged cases.** Together 638256 moves tried, 109623 different moments.

| Case | Moves tried | Moments | Depth reached | Everything tried to depth | Longest time down | Hits |
|---|---|---|---|---|---|---|
| Levy | 124323 | 22276 | 39 | 3 | 425f | 12 |
| Levy, wall | 95013 | 17533 | 29 | 3 | 430f | 8 |
| Lancer | 127015 | 19810 | 38 | 3 | 431f | 10 |
| Lancer, wall | 112826 | 18235 | 35 | 3 | 423f | 12 |
| Shieldbearer | 89782 | 15652 | 29 | 4 | 396f | 13 |
| Shieldbearer, wall | 89297 | 16117 | 28 | 4 | 427f | 11 |
| Levy, lock (reported) | 84147 | 15796 | 28 | 4 | 411f | 8 |
| Levy, ground string (reported) | 3140 | 313 | 7 | 7 | 62f | 2 |

Every line that was followed ended with a standing enemy (`closed`). The longest time down is about 7 s, with unlimited enemy health; whether that is too long is a question for the playtest.

- **Not a proof.** Only the first few moves are tried completely (`exhaustive to`). Deeper, only 400 moments per layer go on: the 200 with the longest time down and 200 chosen with a fixed seed. A loop may hide in what was left out.
- Moments that look alike (positions to 0.2 m, enemy state to 3f, exact weight) are followed once.
- One rhythm: every move as early as possible, or after waits of 8f, at most 3 in a row. Loops that need another timing are not found.
- 10 letters: L H B J D . T A 1 2. **Not tried:** guard, parry, Sever, feints, hits by changing the target, free steering (the stick points at the enemy).
- One enemy at a time (Levy, Lancer, Shieldbearer), 60 Hz, one start distance, one wall distance. No groups, corners, or enemies pushed into each other.
- Every search starts with a fixed opening (Levy B, Lancer BB, Shieldbearer 1HB); that is in addition to the search from nothing.
- `lock` (never one whole free tick, standing allowed) and `ground string` are reported, not judged (I-27). Before D-61 the Levy could be locked for 912f (stopped there) with `B1HBA1HBA1…`; now the longest is 411f.

## Results

Merged state `bbf4755` (`feature/phase-03` up to `1193700`, animated Kael and D-61 included):

| Command | Result |
|---|---|
| `pwsh tools/run_tests.ps1 -MaxProcesses 4 -TimeoutSeconds 1200` | ALL GREEN, exit 0, 0 pending |
| cancels | 38514 of 38514 cells |
| known loops | 18 of 18 break |
| juggles, quick search | 8 of 8 |
| determinism | duel 100 identical runs (20 events), mixed 100 (26 events), 4 processes |
| lint | 412 scripts, 0 errors, 0 warnings |
| `pwsh tools/run_tests.ps1 -SelfTest` (before the last merge, runner unchanged except the shard list) | 21 of 21 |

The run took 537 s, because the computer was at about a fifth of its normal speed (a plain Python loop took 2.5 s) and only 4 processes were allowed. **So it is not known whether the suite now stays near one minute** on a free computer. The last better figure is 73 s, before the animation was merged. Measure again with nothing else running.

No test is pending. Tests report themselves as pending only if a file of Phase 3 is missing.

## Review of D-61

- The changed `test_no_launch_until_it_has_stood_again` says what Combat Design 6 now says. It is stricter than before, not weaker.
- Added: `test_a_hit_starts_the_wait_again`, 60 and 120 Hz: two times 20f with a hit between them do not clear the weight.
- I tried the rule on a throwaway branch before: already 1 free frame breaks the 18 cases, 30f gives the enemy more time (up to 51f free instead of 4 to 7.5f in the Levy lines).

## For the lead to decide

- Guard value 70 of the Shieldbearer is not in the design. It fits: one charged heavy (72) breaks it, the light string needs 7 contacts.
- Weight also counts for hits after a fall; I-26 names only airborne targets.
- Sever has no row in Combat Design 5.3. The tests use the column of the essence art.
- GS-PL counts as light (weight 8, hitstop 3) by choice of the weapon's owner. The test accepts light and heavy.
- `rank_hold_frames`, `max_points` and what makes a combo "different" in the ComboBook are not in the design.
- `AGENTS.md` and `QA_TEST_STRATEGY.md` say the whole suite takes about 40 s; that is outdated.

## Not tested

- No benchmark, no export build, no latency measurement in this phase by QA.
- Nobody has played the kit. `--playtest-log` and its file were not tried in a release build; the kit asks for a dry run first.
- How the loops, the juggle weight and the 30f **feel**.
- Real gamepads, other computers, frame rates that drop during a fight.
- The search at 120 Hz.
