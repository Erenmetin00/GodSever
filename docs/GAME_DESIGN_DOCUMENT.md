# GODSEVER — Game Design Document

Status: Phase 0 draft for review. Overview and connecting document. Where a topic has its own document, that document is canonical and this one only summarises.

## 1. Product

| | |
|---|---|
| Genre | Third-person stylish action, boss-focused, light RPG progression |
| Platform | Windows PC, single-player, offline |
| Engine | Godot 4.7.2 (pinned; see [TECHNICAL_ARCHITECTURE.md](TECHNICAL_ARCHITECTURE.md)) |
| Length | 6–10 hours for a first playthrough |
| Performance | 60 FPS at 1080p on Ryzen 5 5500, RX 6700 XT, 16 GB RAM |

**One sentence:** steal the powers of six gods, combine them mid-combo with six weapons, and use them to bring down the seventh.

**Why play this one:** divinity theft. Every boss is a mechanic you first have to survive and then own.

**Audience:** players who enjoy mastering action games; second, story-driven action players, served by Pilgrim difficulty and assists.

## 2. Pillars

1. **Combat that rewards invention.**
2. **Every god is a verb.** Learn it as an enemy, own it as a tool.
3. **Seven unforgettable duels.** Missions serve the bosses, not the other way round.
4. **Small, dense, finished.** Content that does not reach the quality bar does not ship.

**Not this game:** open world, random loot, crafting, multiplayer, procedural levels, stat grind.

## 3. Loops

- **Seconds:** read, evade or parry, gain Ichor, combo, cast, switch, Sever.
- **Minutes:** encounter, traversal, secret, shrine, encounter, boss.
- **Session:** mission, new essence or weapon, Sanctuary, experiment, next mission.

## 4. Structure and length

Seven linear missions around the Sanctuary, unlocked in order and all replayable.

| Mission | Encounters | Secondary boss | Major boss | New | Target minutes |
|---|---|---|---|---|---|
| 1 Fields of Muster | 6 | — | Varkos | Twin Blades, Wrath | 50 |
| 2 The Radiant Cathedral | 7 | Gilded Confessor | Lumeria | Spear, Flash | 60 |
| 3 The Stilled Hours | 7 | Ninth-Hour Warden | Chronex | Gauntlets, Fracture, third slots | 65 |
| 4 The Hanging Reach | 7 | Khoum | Orvath | Chainblade, Singularity | 65 |
| 5 House of Borrowed Rooms | 6 | Ilse Varn | Vespera | Scythe, Echo | 60 |
| 6 The Quiet Shore | 6 | Last Ferryman | Mortheus | Requiem | 60 |
| 7 The First Throne | 5 | — | Aetherion | Ending | 50 |

Missions 410 minutes plus about 70 minutes of Sanctuary gives **480 minutes, or 8 hours**, including typical retries. Fast players land near 6, thorough ones near 10.

Tutorial: the first 10 minutes of Mission 1. Mechanics are introduced one at a time in fights, with text prompts that can be reopened in the menu. The advanced ones (cancels, resonances) are taught by Sefer as optional trials.

### 4.1 Mission template

1. Quiet opening with a view of the goal.
2. Two or three encounters around a new enemy combination.
3. Traversal section: jump, air dash, short chains. No instant death; a fall costs 80 Vitality.
4. Secondary boss (missions 2–6) followed by a shrine.
5. Escalation: a fight that combines everything, one optional challenge room.
6. Shrine at most 30 s from the boss.
7. Major boss, essence, choice.

Three to five secrets per mission: Fragments, relics, lore. Shrines save, refill Salves and allow loadout changes. Retrying a boss puts the player back in control within 5 s of pressing retry.

## 5. The Sanctuary

One compact space, 30 s from end to end, no loading between areas.

| Function | Character | Opens |
|---|---|---|
| Forge: weapon level, mastery, loadout | Maren | after Mission 1 |
| Training arena: dummy, frame display, trials | Sefer | after Mission 1 |
| Essence altar: slots, ranks, Devour/Temper | The Passenger | after Mission 1 |
| Mission selection, lore, boss replay | Oda | start; replay after Mission 2 |

All four are also reachable from a menu within the hub, so walking is optional.

## 6. Progression and economy

| Resource | Source | Use |
|---|---|---|
| Votive Iron | Missions, first clear | Weapon level 1–5 (all weapons together) |
| Fragments | Secrets, challenges | Essence ranks |
| Offerings | Enemies, style grades | Vitality, Ichor, Salve, air dash, relic slots |

- A normal playthrough reaches weapon level 5 before Mission 7 without grinding. Nothing is missable: missed items can be collected on replay.
- A first playthrough can buy about 70% of the Offering upgrades.
- Mission grade per encounter from Defiance, time and damage taken. Grades give Offerings and cosmetics, never exclusive power.

## 7. Systems and where they are defined

| System | Document |
|---|---|
| Movement, defence, cancels, style, Curse Release | [COMBAT_DESIGN.md](COMBAT_DESIGN.md) |
| Weapons, frame data, mastery | [WEAPON_DESIGN_BIBLE.md](WEAPON_DESIGN_BIBLE.md) |
| Essences, resonances | [DIVINITY_SYSTEM.md](DIVINITY_SYSTEM.md) |
| Bosses, enemies | [BOSS_DESIGN_BIBLE.md](BOSS_DESIGN_BIBLE.md) |
| Story, endings | [NARRATIVE_BIBLE.md](NARRATIVE_BIBLE.md) |

## 8. Additional modes (Phase 14)

In order of value for effort:

1. **Boss replay** (required, in the Sanctuary) and **Boss Rush**.
2. **New Game+**: everything kept, Heretic patterns available from the start.
3. **Ordeals**: 12 fixed challenge fights with modifiers.
4. Optional: an endless arena. First candidate for cutting.

No mode requires new enemies or animations.

## 9. User interface and accessibility

**Interface:** Vitality, Ichor, essence cooldowns and Curse at bottom left; Defiance at the right; boss health and Resolve at the bottom. Hides out of combat. Scales 80–150%.

**Accessibility (requirements, not extras):**

| Area | Options |
|---|---|
| Input | Full remapping, one-handed presets, hold or toggle for guard, charge and sprint, single buttons for chords, buffer up to +6f |
| Timing | Perfect windows +3f or +6f, game speed 70–100% (single-player, grades still count) |
| Combat | Damage taken 0–100%, automatic combo, automatic targeting |
| Vision | Shape plus colour plus sound for attack classes, 3 colour presets, high-contrast outlines, text size from 24 px at 1080p |
| Motion | Camera shake, hitstop, FOV, motion blur, zoom each 0–100% |
| Hearing | Subtitles with speaker and direction, visual cues for important sounds |
| Photosensitivity | Reduced flashes; no more than 3 per second |

Assists never lock endings, story or achievements.

## 10. Audio direction

Low choirs, bowed metal and struck stone rather than a rock soundtrack. Each god has an instrument that joins the Sanctuary music after their death. Boss music follows phases. Attack classes have distinct sound cues that take precedence in the mix.

## 11. Success criteria

| Goal | Measure |
|---|---|
| Combat is satisfying | Slice gate: median ≥ 5.5 of 7 from at least 8 external testers |
| Divinity theft carries the game | ≥ 70% name an essence or combination among their favourite moments |
| Bosses are fair | ≥ 80% of deaths can be explained by the player |
| Length is right | Median first playthrough 6–10 hours |
| Technically clean | [PERFORMANCE_BUDGET.md](PERFORMANCE_BUDGET.md) met; zero known progress blockers |

## 12. Business assumptions (unverified)

Premium purchase, no microtransactions, Steam as the first store. Price, market size and demand have **not** been researched. A demo made from the Phase 6 slice is the cheapest way to test demand.
