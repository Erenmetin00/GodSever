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

## 2. Assumptions

| ID | Assumption | Checked in |
|---|---|---|
| A-01 | One person plus AI assistance, no confirmed team or budget | Answer to O-01 |
| A-02 | 45% uptime in boss fights | Phase 6 |
| A-03 | 0.5–1 day per animation clip | Phases 6–7 |
| A-04 | 60 Hz feels direct enough at 240 Hz | Phase 1 |
| A-05 | Blender 5.3 `.glb` files import cleanly | Phase 1 |
| A-06 | GDScript is fast enough for 9 actors | Phases 2 and 5 |
| A-07 | Ichor income of about 3 per second | Phase 4 |
| A-08 | Demand for the game exists | Demo after Phase 6 |

## 3. Open decisions

| ID | Question | Recommendation | Needed by |
|---|---|---|---|
| **O-01** | Who works on this, with what money and time? | Decide the full scope only at the gate; until then plan only to the slice | Phase 6, better now |
| **O-02** | Approve changes P1–P3 (Roadmap §3)? | Yes, all three | Phase 2 |
| **O-03** | Where do animations come from: animator, licensed motion capture, own work? | Licensed base for locomotion and reactions; an experienced animator for attacks | Phase 6 |
| O-04 | Where is the repository hosted, including large files? | Private repository; compare LFS costs before the first art commit | Local: Phase 1. Host: Phase 3 |
| O-05 | Full, partial or no voice acting? | Partial: important scenes and combat | Phase 9 |
| O-06 | Minimum specification? | Set after slice tests on other machines | Phase 7 |
| O-07 | Second language, for example Turkish? | Yes; build the system from the start | Phase 9 |
| O-08 | 60 or 120 Hz? | Stay at 60 unless measurement in Phase 1 shows a clear gain **and** one tick stays under 2.75 ms in Phase 2 | Phase 2 |
| O-09 | Check of title and names | Before the first public appearance | Before demo |
| O-10 | D3D12 or Vulkan as default? | Decide with measurements | Phase 1 |

## 4. Template

```
| D-xx | YYYY-MM-DD | Decision | Reason (with data, if any) | Rejected |
Replaces: D-yy (if applicable)
```
