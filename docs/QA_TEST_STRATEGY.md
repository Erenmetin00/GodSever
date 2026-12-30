# GODSEVER — QA and Test Strategy

Status: matches Phase 2. Current results are in the phase reports, not here.

## 1. Rules

1. Results are only reported from actual runs, with commit, date, build and command.
2. "Not tested" is a valid status. "Should work" is not.
3. Automated tests prove rules. Only people can judge feel.
4. A fixed bug gets a test, if it can be tested automatically at reasonable cost.

## 2. Layers

| Layer | Tests | Tool | When |
|---|---|---|---|
| Data linters | Frame data, IDs, references, budgets | GDScript, headless | every commit |
| Unit | Resolver, buffer, cancels, damage, style, saves | GUT | every commit |
| Integration | Actor scenes, state machines, pools | GUT | every merge |
| Scenarios | Recorded inputs against expected events | own runner | every merge |
| Performance | Scenes from the performance budget | own runner | weekly, before each phase end |
| Exploratory | Feel, camera, edge cases | checklist | every build |
| Playtests | Fun, fairness, comprehension | protocol §6 | Phases 3, 6, 8, 11, 15 |

The whole run should finish in about a minute so that it actually gets used (about 40 s in Phase 2, 75 s after Phase 3; suites run in parallel).

What exists in Phase 3:

| Suite of `run_tests.ps1` | Content |
|---|---|
| `lint` | Every script parses, no warnings |
| `framedata` | Linter for actions, §3 |
| `unit`, `integration` | Written by the authors of the code |
| `acceptance` | Written independently, from the design documents. Includes `acceptance/combat`: every defence against every attack class, every window at 60 and 120 Hz |
| `acceptance/cancels` | Every Greatsword action, frame, follow-up and contact at 60 and 120 Hz with the real player; the runner fails if a case is missing |
| `acceptance/juggle*` | Searches real fights for endless combos; every loop ever found stays as a test. `tools/search_juggles.ps1` looks much deeper and takes long |
| `scenarios` | The same fight 100 times in 4 processes; all events must be equal, also without `Visual` |

`-SelfTest` proves that the runner notices failures, broken files and endless loops.

Command (needs PowerShell 7; Godot in a path without spaces). Do not call GUT directly to judge a result, because it returns 0 when a test file does not parse:

```powershell
pwsh tools/run_tests.ps1
```

GUT returns 0 when everything passes and 1 on failure. **Pending tests do not affect the return code**, so the count of pending tests is checked separately.

## 3. Data linters

Existing: frame data, weapon balance and tables, fairness without the 36f of off-screen attacks (K-24). Clip lengths are compared in `tests/integration/animation`. The others are planned.

| Linter | Checks |
|---|---|
| Frame data | S, A, R > 0; Cancel lies after the last active frame and not beyond Total; hits lie within active frames |
| Animation | Clip length equals Total ±1 frame; name exists |
| Weapon balance | String DPS inside 100–125 |
| Fairness | Telegraph ≥ 24f or ≥ 36f for Unparryable; hit ≤ 350; sequence ≤ 700; tracking stop ≥ 8f |
| Essences | All 15 pairs exist; caps kept; at most 8 i-frames |
| References | No missing resources, no duplicate IDs |
| Assets | Names, triangles, bones, texture sizes, licence entry |
| Text | Every key exists; no literal player-visible text |

## 4. Priorities for unit tests

- **Hit resolver:** every defence state against every attack class (table-driven). First and last frame of every window, plus the frame before and after each.
- **Input buffer:** expiry, priority, input during hitstop, two inputs in one tick.
- **Cancels:** every commitment tag against every action class, in startup, active and recovery.
- **Damage:** cap at +60%, order of modifiers, stored Requiem damage not multiplied twice.
- **Derived hits:** no infinite chains for all 15 resonances, 60 s of simulated attacks.
- **Save:** migration, damaged file, interruption while writing, full disk, backup.
- **Pools:** no state left behind after `release`.

Target: 90% of branches in `src/combat` that hold pure logic. No coverage target for visuals.

## 5. Scenarios

Recorded inputs plus seed, run headless, with expected *events* rather than positions ("parry at tick 212, Resolve −40"). Minimum set: each weapon's strings, a clear of each boss without damage, all resonances. Physics may differ slightly between machines, so positions are compared with tolerance.

**Benchmarks are tests of release builds too.** Release builds do not check calls on freed objects, so a fight must also run in an exported build, several times. Look at the exit code and at `not_valid_for_acceptance_because`, not only at the numbers: in Phase 2 one benchmark measured an empty room and another crashed now and then.

## 6. Playtests

- Slice gate: at least 8 external people, at least 5 with experience in the genre. They are not helped. Input and events are recorded with consent, locally.
- After each boss: what killed you, what should you have done, how did it feel (1–7), what would you tell a friend.
- Interviews start with open questions; the rating comes before the discussion.
- Eight people reveal problems, not percentages. Percentages in this documentation are guide values and are read as counts (6 of 8), not as statistics.
- Developers and friends who saw the game earlier do not count as external.

## 7. Bugs

| Severity | Meaning | Limit for release |
|---|---|---|
| S1 | Crash, lost save, cannot continue | 0 |
| S2 | Broken mechanic, unfair death, major visual fault | 0 |
| S3 | Noticeable, can be worked around | at most 20, each accepted by decision |
| S4 | Cosmetic | no limit |

Report: build, steps, expected, actual, frequency, recording.

## 8. Manual checklist per build

Start and exit; new game and load; keyboard/mouse and gamepad including unplugging; Alt+Tab; windowed, borderless and full screen; 1080p and 1440p; 60, 144 and 240 Hz; all assists; death during transitions; pause in every state; boss retry 10 times; no errors in the log.

## 9. Compatibility

Available hardware covers one machine. NVIDIA and Intel graphics, laptops, lower memory and other controllers are **untested gaps** and need external testers by Phase 15 at the latest, better with the slice demo.

## 10. Release criteria

All linters and tests pass; performance budget kept in every mission; 5 complete playthroughs including both endings and all difficulties; 2-hour endurance run without growing memory; licence register complete; no S1 or S2 bugs.
