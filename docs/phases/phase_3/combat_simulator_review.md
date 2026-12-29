# Combat Simulator v2: review

An external Python package, evaluated outside the project. **Nothing was integrated.**

## Recommendation: do not adopt; keep two ideas

The arithmetic is right and it agrees with our frame data, but our linter already checks the same things on the real files. The parts that go further (fights, win rates, juggles) rest on invented player behaviour and on rules that differ from our game. Its data are a copy of the Phase 0 tables, so adopting it would create a second source of truth.

Worth taking over later, written by us:

1. **Stagger rule in the linter:** "the Greatsword has the highest string stagger" (K-29) is not in our linter. It makes sense with the second weapon and after the decision on K-29; with the table as it is, it would fail.
2. **Expected time to kill for bosses** as a small table calculation in Phase 6, once playtests give a measured uptime.

## How it was run

All Python files were read first: file access only, one `subprocess` call to its own extraction script, no network, no `eval`. It ran in its own venv with `python -I -B`; checksums show that the package did not change. Its tests: **64 passed**. The GDScript exporter was neither read nor run. Optimiser, charts and report were read, not run.

## Numbers compared

Own script, reading our `.tres` files directly.

| Topic | Ours | Simulator |
|---|---|---|
| Frame data, power, stagger, tag of 16 Greatsword actions | — | no differences |
| Greatsword string | 120 frames, **125.00 DPS**, 25.00 stagger/s | 121.95 / 24.39 as shipped (counts C); **125.00 / 25.00** when counting C − 1 |
| 120 s on a dummy | not measured | 122.03 DPS; 125.00 after patching to C − 1 |
| Other weapons, C − 1 | 120, 114, 123, 107, 124 (Weapon Bible) | 120.0, 113.6, 123.2, 106.6, 123.5 |
| Highest string stagger | Gauntlets 25.3, Greatsword 25.0 (K-29) | its check passes, because counting C gives 24.00 and 24.39 |
| Airtime of a 3.2 m launch | 47 frames (calculated from the Levy's values) | 47 frames |
| Weight of L4 and AL3 | heavy, 18 | light, 8 |
| BH + AL1–AL3 | 59 | 49 |
| BH, AL1, AL2, double jump, AL1–AL3 | 75 | not modelled: no double jump in its plan |
| the same, ending with AH | 93 | — |

By our data one double jump therefore stays below the limit of 100. This is a sum of weights; nobody has checked in the game whether the hits connect in time.

Its audit against our current documents reports one failure, the string DPS of all six weapons. That is its counting, not our error.

## Assumptions that contradict our game

| Simulator | Our game |
|---|---|
| A36: an attack lasts C frames | C − 1; the next one plays frame 1 on the Cancel frame |
| A46: an air dash restarts the aerial string | Only a double jump does (I-10) |
| A23: AL3 is light for juggling | Heavy |
| AL3 keeps the target in the air, the string can go on | AL3 slams it to the ground; only AL1 and AL2 can be repeated |
| One launch is one calculation, the weight ends with it | The weight lasts until the enemy stands again, across several launches (I-26) |
| Only light aerials hold the target | Every hit without slam holds it, until the weight reaches 100 |
| A07: reaction follows from the class | Set per hit in the data |
| AH is one hit | Fall and landing |

Agrees with ours: the launcher counts its own weight (A43), 30% damage on guard break (A08).

**Not modelled at all:** reach, hit shapes, movement, hitstop as felt, camera, several enemies. The player is a set of invented probabilities. One run (Greatsword against Varkos, 200 fights, no Curse) gave 29.5% wins; this says something about those probabilities, not about our boss.

## Import of our data

Its importer stops at our weapon folder with an error (`'weapon'` missing). It expects flat fields and skips sub-resources, where our hits are. A converter would be needed.
