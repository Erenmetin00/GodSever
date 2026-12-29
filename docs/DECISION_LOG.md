# GODSEVER — Decision Log

Entries are not deleted. A changed decision gets a new entry that names the old one. **All decisions below are proposals until Phase 0 is approved.**

## 1. Decisions

| ID | Date | Decision | Reason | Rejected |
|---|---|---|---|---|
| D-01 | 2026-12-29 | Godot 4.7.2, pinned | Installed, starts, documentation available | 4.3 (only its export templates are installed) |
| D-02 | 2026-12-29 | Statically typed GDScript | .NET not installed; fast iteration | C#, C++ from the start |
| D-03 | 2026-12-29 | Jolt, Forward+, D3D12 with Vulkan as fallback | Defaults for new projects since 4.6 | Godot Physics, Compatibility renderer |
| D-04 | 2026-12-29 | 60 Hz simulation, data in 60ths of a second | Direct mapping; 120 Hz possible later | Data in seconds |
| D-05 | 2026-12-29 | Logic leads, AnimationTree only shows | Testable, comparable | Logic in animation graph or method tracks |
| D-06 | 2026-12-29 | Hit detection by shape queries along baked paths | No tunnelling, headless | `Area3D` signals |
| D-07 | 2026-12-29 | Own clock per actor | Hitstop and slow affect only those involved | `Engine.time_scale` |
| D-08 | 2026-12-29 | Dash chain rule instead of stamina | Brief excludes stamina; unlimited invulnerability would remove all danger | Stamina, cooldown |
| D-09 | 2026-12-29 | Defiance gives resources, no damage | Damage bonus favours those already ahead | Damage multiplier |
| D-10 | 2026-12-29 | 98 weapon actions at launch | Low end of 15–25; quality first | 25 per weapon |
| D-11 | 2026-12-29 | Weapon level shared by all weapons | Encourages experimenting | Level per weapon |
| D-12 | 2026-12-29 | Resonances from 6 operations | 15 pairs without 15 special scripts | Individually scripted pairs |
| D-13 | 2026-12-29 | `DERIVED` hits trigger nothing | Excludes endless loops by design | Individual exceptions |
| D-14 | 2026-12-29 | Loss of humanity through choices, not use | Would otherwise punish the signature mechanic | Hidden corruption meter |
| D-15 | 2026-12-29 | Both endings open to everyone | No one locked out by uninformed early choices | Ending by counter |
| D-16 | 2026-12-29 | Orvath without wall walking or arena rotation | Camera, navigation, motion sickness | Free gravity direction |
| D-17 | 2026-12-29 | Vespera copies the most used actions from a list | Affordable, fair, teaches variety | Learning AI, inverted controls |
| D-18 | 2026-12-29 | Aetherion gives no essence | Six essences for seven gods; the ending is the reward | Seventh essence |
| D-19 | 2026-12-29 | Gods masked, at most 4.2 m | Costs, camera | Giant bosses, detailed faces |
| D-20 | 2026-12-29 | Attack movement from extracted curves | Tunable and fair | Pure root motion |
| D-21 | 2026-12-29 | Saves as JSON with version and backup | Resource files can carry scripts | `.tres` |
| D-22 | 2026-12-29 | GUT 9.7.1 as the only planned plugin | Listed for 4.7.x | Own test framework |
| D-23 | 2026-12-29 | Art sources on D:, outside the project | 26 GB free on C: | Everything in the project folder |
| D-24 | 2026-12-29 | Baked global illumination | Budget; static places | Real-time GI |
| D-25 | 2026-12-29 | Later bosses at concept depth only | The slice will change the framework | Full tables for all |
| D-26 | 2026-12-29 | Phase 0 approved, Phase 1 started by the owner | | |
| D-27 | 2026-12-29 | Weapon switch has its own buffer slot | Switch followed by attack must keep both presses | Four families only |
| D-28 | 2026-12-29 | A dash can be left by a jump from frame 10 | First frame after the i-frames; provisional, to be judged by feel | Only at the end |
| D-29 | 2026-12-29 | Gamepad lock-on waits up to 6f for L3 | Otherwise Curse Release would toggle the lock | 1-tick rule without exception |
| D-30 | 2026-12-29 | D3D12 stays default (closes O-10) | Test room, release, 1080p: avg 0.88 ms against 0.98 ms with Vulkan, p99 1.19 against 1.34 | Vulkan as default |
| D-31 | 2026-12-29 | Stay at 60 Hz for now | 120 Hz saves about 4 ms to the end of the frame on average (12.3 to 8.4 ms, V-Sync at 240 Hz), but halves the CPU time per tick. Final decision after combat exists | 120 Hz now |
| D-32 | 2026-12-29 | The camera smooths the height of the feet by at most 0.3 m | Steps moved it 0.23 m in one tick | Raw height |
| D-33 | 2026-12-29 | Release exports open a window for a moment | Headless exports contained no baked shaders | Headless export |
| D-34 | 2026-12-29 | Phase 1 approved, Phase 2 started by the owner | Owner played the build; control, movement and camera were liked | |
| D-35 | 2026-12-29 | Attack motion as frame/metre keys instead of `Curve3D` | `Curve3D` has no time axis | `Curve3D`, normalised `Curve` |
| D-36 | 2026-12-29 | One weapon path per action | Hit, visual and trail cannot differ | Path per hit |
| D-37 | 2026-12-29 | Known problems get their own register, `docs/KNOWN_ISSUES.md` | Owner asked to keep unmet criteria on record across phases | Only in phase reports |
| D-38 | 2026-12-29 | Interpretations I-01 to I-19 of `phases/PHASE_2_PLAN.md` apply | The design leaves these points open; provisional until the owner has played | |
| D-39 | 2026-12-29 | After a launcher, aerial attacks wait until Kael rises no faster than 9.5 m/s | An early press left him hanging below the target | Attack at once |
| D-40 | 2026-12-29 | A hit no longer restarts the Levy's pause; 20f pause after a hit | It almost never attacked an aggressive player | Restart |
| D-41 | 2026-12-29 | Knockback goes away from the attacker with 35% lean to the swing | Reads better than pure swing direction; provisional | |
| D-42 | 2026-12-29 | Placeholder Kael is dark | Effects were unreadable on white | White |
| D-43 | 2026-12-29 | A jump press at most 8f before landing waits for the ground (closes O-12) | Owner's decision. It falls back to the double jump, so no press is lost | Double jump at once |
| D-44 | 2026-12-29 | Salve: movement family, 8f, priority 35 (closes O-11) | Owner's decision; below Jump, above essences. The healing itself is not built yet | |
| D-45 | 2026-12-29 | Stay at 60 Hz (closes O-08) | Owner's decision; one tick at 120 Hz took 2.93 ms, limit 2.75 | 120 Hz |
| D-46 | 2026-12-29 | Roadmap changes P1 to P3 accepted (closes O-02) | Owner's decision | |
| D-47 | 2026-12-29 | String DPS counts C − 1 (closes K-18) | The game follows the definition of Cancel; the formula counted one frame too many per light. The Combat Simulator v2 found it, the game measured 125.00. The feel the owner approved stays untouched | Start the next attack one frame later |
| D-48 | 2026-12-29 | Phase 2 approved, Phase 3 started by the owner | Owner played the build and liked the combat system for this stage | |
| D-49 | 2026-12-29 | Interpretations I-20 to I-33 of the Phase 3 plan are built as written there; Combat Design follows them | Gaps in the design had to be closed to build it. **Provisional until the owner has played them** | |
| D-50 | 2026-12-29 | Repeated parry, hitstop of guarded hits, class of L4 and DL (closes K-22) | See I-32; provisional | |
| D-51 | 2026-12-29 | A perfect dodge or parry pays once per enemy attack (closes K-23) | Paid per hit, an attack with many hits would be worth more than a hard one | Per negated hit |
| D-52 | 2026-12-29 | Defiance: no decay for 120f after a new rank, cap 1500, enemies count up to 25 m, a shield hit connects | Without the pause a rank was lost again before it could be read; provisional | |
| D-53 | 2026-12-29 | Juggle weight also counts on the ground after a fall | Extends I-26: otherwise repeated knockdowns keep an enemy down for ever | Airborne only |
| D-54 | 2026-12-29 | Shieldbearer: guard value 70, shield covers 70° to either side | First guess: one Condemn breaks it, the light string needs 7 contacts | |
| D-55 | 2026-12-29 | Combat Simulator v2 is not adopted | Its sums are right, but our linter already does them, its data count Cancel differently, its juggle rules contradict ours, and its fights rest on invented player odds ([review](phases/phase_3/combat_simulator_review.md)). Its finding about the DPS formula was used (D-47) | |
| D-56 | 2026-12-29 | Telegraphs get an opaque dark rim and undo tone mapping | Amber looked yellow on the screen; lowest simulated edge contrast is now 3.4:1 | |
| D-57 | 2026-12-29 | Progress and settings are saved as checked JSON with a backup, written by the played room only | No autoload needed yet; menus come in Phase 5 | Godot resources, which can run code when loaded |
| D-58 | 2026-12-29 | GODSEVER Blender Tools v0.2.0 are not adopted as an add-on | It takes the weight shift of in-place clips for travel and removes it without an error, and it does not check the two things we depend on; GPL code would need a decision ([review](phases/phase_3/blender_tools_review.md)). Two ideas may be written anew: import checks, LOD distances | |
| D-59 | 2026-12-30 | The repository is on GitHub, public, with LFS (closes O-04) | Owner's instruction. Watch the LFS quota before the first large art commit; everything pushed is public | |
| D-60 | 2026-12-30 | In attacks the weapon is drawn on the hit path and the hands follow by IK, not the other way round | Between two keyed frames clip and path differ by up to 27.5 cm; what is seen must be what hits | Weapon hangs on the hand |
| D-61 | 2026-12-30 | Juggle weight clears after 30f of standing freely without a break, not at the first free tick | The search found nine endless loops that launched the enemy again within the tick in which it stood; all nine break now. 30f is a first guess | Protection from launches after getting up |

## 2. Assumptions

| ID | Assumption | Checked in |
|---|---|---|
| A-01 | One person plus AI assistance, no confirmed team or budget | Answer to O-01 |
| A-02 | 45% uptime in boss fights | Phase 6 |
| A-03 | 0.5–1 day per animation clip | Phases 6–7 |
| A-04 | 60 Hz feels direct enough at 240 Hz | Software side measured; feel open, owner |
| A-05 | Blender 5.3 `.glb` files import cleanly | **Confirmed** for a simple rigid-skinned figure in Phase 1; real characters in Phase 7 |
| A-06 | GDScript is fast enough for 9 actors | Phases 2 and 5 |
| A-07 | Ichor income of about 3 per second | Phase 4 |
| A-08 | Demand for the game exists | Demo after Phase 6 |

## 3. Open decisions

| ID | Question | Recommendation | Needed by |
|---|---|---|---|
| **O-01** | Who works on this, with what money and time? | Decide the full scope only at the gate; until then plan only to the slice | Phase 6, better now |
| ~~O-02~~ | Approve changes P1–P3 (Roadmap §3)? | Closed by D-46 | — |
| **O-03** | Where do animations come from: animator, licensed motion capture, own work? | Licensed base for locomotion and reactions; an experienced animator for attacks | Phase 6 |
| ~~O-04~~ | Where is the repository hosted? | Closed by D-59 | — |
| O-05 | Full, partial or no voice acting? | Partial: important scenes and combat | Phase 9 |
| O-06 | Minimum specification? | Set after slice tests on other machines | Phase 7 |
| O-07 | Second language, for example Turkish? | Yes; build the system from the start | Phase 9 |
| ~~O-08~~ | 60 or 120 Hz? | Closed by D-45 | — |
| O-09 | Check of title and names | Before the first public appearance | Before demo |
| ~~O-10~~ | D3D12 or Vulkan as default? | Closed by D-30 | — |
| ~~O-11~~ | Salve has a button but no buffer window or priority. Which? | Closed by D-44 | — |
| ~~O-12~~ | A jump press shortly before landing uses the double jump if it is still available. Wanted? | Closed by D-43 | — |

## 4. Template

```
| D-xx | YYYY-MM-DD | Decision | Reason (with data, if any) | Rejected |
Replaces: D-yy (if applicable)
```
