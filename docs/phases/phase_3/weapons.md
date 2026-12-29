# Phase 3 — Weapons: report

Branch `phase-03/weapons`. Interpretations I-xx: [PHASE_3_PLAN.md](../PHASE_3_PLAN.md).

## What exists

- **Greatsword data complete:** PL, HC, TH, AH, WA and SW as `data/weapons/greatsword/attack_gs_*.tres`, in the weapon file with 16 slots. Frame data, power and stagger equal the Weapon Bible (linter). Paths are written by hand as key poses; there are no clips yet, and the look is not judged.
- **The ten approved actions keep their numbers.** Only `animation` is set to `kael_gs_<slot>`; L2 also got the pause window (14–30f, `gs_pl`).
- **Bake guard (K-25):** `src/weapons/authoring/bake_greatsword.gd` compares by default. It writes only the slots named with `-- --write=pl,hc`, reports every field that differs and ends with 1 on a difference or an unknown slot. There is no "all" on purpose.
- **Linter (K-24):** `sequence_rules.gd` (fairness rule 3) and `field_rules.gd` (juggle weight, charge, pause window, plunge, absorb).

## Decisions

| Action | Decision |
|---|---|
| PL | Light class (hitstop 3, juggle 8), but Stumble and flinch armour |
| HC | Knockdown, guard crush. Levels 20f × 1.0, 45f × 1.6. Skips 20f; until then it stays near the pose of H at frame 20, so H can turn into it |
| TH | Thrust, 5.0 m forward |
| AH | Two groups: fall (28 / 8, frames 15–19) and landing (64 / 18, frames 20–22), together the 92 / 26 of the table |
| WA | Absorbs in frames 1–20 at 50%, strikes in 22–26, priority 25 |
| SW | Falling cut from over the left shoulder |

**Contract for the plunge runner:** repeat frame 19 (last group's first frame − 1) until the ground is reached, then go to the landing group. Elapsed time must keep moving over that frame, otherwise the scanner sweeps nothing. The linter makes sure that neither path nor motion moves on it.

**Known compromise:** a path has one radius. AH needs 1.5 m for the landing, so the fall hits are as wide.

## What the linter checks, and what it cannot

Rule 3: hits belong to one sequence when the shortest pause the data allow is below reaction + 2 frames (the first i-frame of a dash). Followups, loops and sequences starting inside an action are followed, up to 24 actions. Assumptions are strict: Kael takes every hit, no tech roll, broken guard on Crushing and Clash, immunity of rule 4 ignored.

Not checkable from the data:

- **36f for off-screen attacks.** No field says that an attack may start off-screen, and under I-30 none does. The first ranged enemy needs such a field in `EnemyAttackData`; then the rule is one line. K-24 should stay open for this part.
- **Two enemies at once**, and attacks an enemy picks one after the other. Only followups are visible.
- **Followups of enemies are not used by any data yet.** Rule 3 is proven with planted samples only.
- The class of hits with hitstop 1, 4 or 5: juggle weight 8 and 18 are both accepted.

## Results

| Command | Result |
|---|---|
| `run_tests.ps1 -Suites lint,framedata,tests/unit/combat/rules` | green; 22 actions, 0 errors; 98/98 |
| `run_tests.ps1` (full, once) | **not green**, three failures, see below. Unit 267/267, integration 366/367, acceptance 84/85, combat acceptance 86/86, scenarios 31/32, determinism passed |
| Bake with a planted difference (H knockback 1.5) | reported, exit 1, file unchanged |
| Linter on a copy of the 10 enemy attacks of `phase-03/enemies` (state of that day) | 0 errors |

Failures of the full run:

1. `test_combat_room.gd` expects 10 actions in the weapon; there are 16. **Needs a change by its owner** (line 38).
2. `test_camera_stays_out_of_walls_at_20_points`: engine warning about camera interpolation. It failed in all 3 runs here and in 2 of 2 runs on an exported copy of the base commit 721357b, so it is not from this branch. Cause not investigated; other agents were using the computer.
3. `test_randomness_outside_the_arena_is_caught` failed once and passed in the 8 other processes that ran afterwards. The test relies on unseeded random numbers; a coincidence is likely, not proven.

## Not tested

- Nothing was played. Feel, readability and look of the six new actions are open.
- Charge, pause string, plunge and absorb at runtime: here only the data and hit paths exist, and the tests move the paths without that logic.
- PL, HC, TH, AH, WA and SW against the enemies of the other branch.
