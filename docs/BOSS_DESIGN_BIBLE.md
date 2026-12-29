# GODSEVER — Boss Design Bible

Status: Phase 0 draft for review. **Canonical for** boss identity, phases, attack tables and health. Fairness limits come from [COMBAT_DESIGN.md](COMBAT_DESIGN.md) §7.5 and bind every table here.

Depth is deliberate: Varkos is specified to implementation level because he is the Phase 6 slice. Other bosses are specified to concept level with signature attacks. Detailing them before the slice proves the framework would be wasted work.

## 1. What makes a boss here

Each major boss asks **one question** that no other boss asks, and gives as reward the essence that answers it.

| # | Boss | Question to the player | Essence | Phases |
|---|---|---|---|---|
| 1 | Varkos, God of War | Can you hold your ground and parry? | Wrath | 3 |
| 2 | Lumeria, Goddess of Light | Can you close distance and read feints? | Flash | 3 |
| 3 | Chronex, God of Time | Can you act on rhythm instead of reflex? | Fracture | 3 |
| 4 | Orvath, God of Gravity | Can you fight from the air and control position? | Singularity | 3 |
| 5 | Vespera, Goddess of Memory | Can you beat your own habits? | Echo | 3 |
| 6 | Mortheus, God of Death | Can you manage a debt? | Requiem | 3 |
| 7 | Aetherion, The First God | Can you use everything you took? | none; the ending | 4 |

## 2. Shared architecture

Every boss is assembled from the same parts; identity comes from data plus **one bespoke mechanic module** per boss.

| Part | Shared or bespoke |
|---|---|
| Health, Resolve, Broken, Sever window | shared |
| Phase controller (thresholds, transitions, arena events) | shared, driven by `BossPhaseData` |
| Attack selector (utility scores, cooldowns, no more than 2 repeats) | shared, driven by `BossAttackData` |
| Attack executor (telegraph, active, recovery, tracking limits) | shared |
| Mechanic module | **bespoke, one per boss** |
| Arena controller | shared base, bespoke events |

Selector rules: scores combine range band, angle, recent use, player state and phase weight. Bosses may react to a heal at most once every 20 s. They never read raw input; they see only what a spectator could see, with a 12f perception delay.

**Difference test:** if two bosses can be described with the same sentence once names and visuals are removed, one goes back to design.

**Phase transitions** last at most 6 s including any invulnerability, and are skippable after the first viewing. Damage beyond a threshold is not lost: up to 3% of maximum health carries into the next phase.

## 3. Health budget

`Health = 122 DPS × WeaponLevel × Build × 0.45 uptime × target seconds`, rounded. "Target seconds" is the pure fighting time of a successful first clear. The table was made with 122 DPS; the exact value of the Greatsword is 125 (Weapon Bible §1.2), so real times are about 2.4% shorter. The health values stay until the Phase 6 slice measures them.

| Boss | WeaponLevel | Build | Target s | Health | Resolve |
|---|---|---|---|---|---|
| Varkos | 1.00 | 1.00 | 240 | 13000 | 800 |
| Lumeria | 1.12 | 1.05 | 255 | 16500 | 800 |
| Chronex | 1.12 | 1.10 | 270 | 18500 | 850 |
| Orvath | 1.25 | 1.15 | 285 | 22500 | 900 |
| Vespera | 1.25 | 1.20 | 285 | 23500 | 850 |
| Mortheus | 1.38 | 1.25 | 300 | 28500 | 950 |
| Aetherion | 1.50 | 1.30 | 360 | 38500 | 1000 |

Sever damage and Broken windows shorten these times by roughly 10–20%. If playtests run long, health is reduced; attack damage is not raised.

## 4. Varkos — God of War (vertical slice)

**Fantasy:** a 3.2 m general who has won every battle by never retreating. **Question:** hold your ground. **Rig:** large humanoid. **Weapon:** a war-standard used as halberd, plus a tower shield he discards.

**Bespoke mechanic — Challenge.** Varkos plants his standard and raises a ring of spears (9 m radius) for up to 15 s. Inside it, perfect parries deal double Resolve damage; leaving it early gives him +15% attack speed for 10 s. The player chooses how aggressive the fight becomes. Dashing out is always possible.

**Arena:** Field of Muster, a 28 m circle. Four siege pillars can be broken by his charge; hitting one stuns him for 120f and costs 100 Resolve. Broken pillars leave low rubble that blocks spear volleys.

### 4.1 Phases

| Phase | Health | Change |
|---|---|---|
| I — The General | 100–65% | Shield and standard. Teaches dodge, parry, guard breaking. The shield blocks frontal lights. |
| II — The Duelist | 65–30% | Throws the shield away (it stays as an obstacle). Faster chains, Challenge appears. |
| III — The Last Soldier | 30–0% | Standard snaps into two weapons. New rhythm, no new rules. Spear volleys from the dead army. |

### 4.2 Attacks

T = telegraph frames of the first hit. Later hits of a chain have at least 14f between them.

| ID | Attack | Phase | T | Damage | Class | Range | Recovery | Answer |
|---|---|---|---|---|---|---|---|---|
| VK-01 | Standard Sweep | I–III | 28 | 140 | Normal | 0–5 m | 40 | dodge in, parry |
| VK-02 | Two-Beat Thrust | I–II | 26 | 110 + 130 | Normal | 2–7 m | 44 | parry both |
| VK-03 | Shield Wall Rush | I | 40 | 200 | Crushing | 6–14 m | 70 | sidestep; lure into a pillar |
| VK-04 | Overhead Decree | I–III | 38 | 260 | Clash | 0–5 m | 60 | parry for 80 Resolve |
| VK-05 | Boot | I–II | 24 | 90 | Crushing | 0–2 m | 36 | dodge back; punishes hugging |
| VK-06 | Muster Leap | II–III | 44 | 240 | Unparryable | 8–18 m | 66 | dash through on landing |
| VK-07 | Duelist's Chain | II–III | 26 | 90 ×3 + 150 | Normal, last Clash | 0–6 m | 56 | parry the rhythm |
| VK-08 | Challenge | II–III | 48 | 0 | — | self | 30 | stay, or leave |
| VK-09 | Spear Volley | III | 54 | 120 per spear | Normal | arena lanes | — | move between lanes, rubble |
| VK-10 | Broken Oath | III | 30 | 80 ×4 + 180 | Normal, last Crushing | 0–7 m | 80 | parry, then dodge the last |
| VK-11 | Grab: Conscript | II–III | 42 | 300 | Unparryable | 0–3 m | 74 | dodge |

VK-07 deals 420 and VK-10 deals 500 in total, both below the 700 sequence cap. Tracking stops 8f before each active frame.

**Difficulty curve:** phase I is winnable with dodge alone; phase II rewards parrying; phase III mixes known attacks at new intervals. Heretic adds a delayed variant of VK-04 and VK-07.

**Sever:** Kael breaks the standard and pins him with it. **Defeat:** he asks to be killed standing.

## 5. Lumeria — Goddess of Light

**Question:** close distance and read feints. **Rig:** human-proportioned, 2.6 m, floating skirts hide the legs, which lowers animation cost. **Arena:** cathedral nave with six rotating mirrors.

**Mechanic — Refraction.** Lumeria splits into up to 3 images. The real one always casts a shadow and carries the only sound of breathing; both cues must work alone. Beams bounce from mirrors along visible lines. Kael can turn a mirror with a heavy attack, to block a beam or to send it back (90 Resolve).

| Phase | Health | Change |
|---|---|---|
| I | 100–70% | Beams and lances at range, retreats when approached |
| II | 70–35% | Images; attacking a false one costs 60 Vitality and position |
| III | 35–0% | The windows break; darkness, only her light shows the floor |

Signature attacks: *Benediction* (sweeping beam, T 45, 180, Normal), *Seven Lances* (T 36, 70 each, Normal), *False Dawn* (T 60, 240, Unparryable flash, answered by standing in a mirror's shadow), *Lantern Step* (T 26, 130, Normal, teleport slash).

**Photosensitivity:** no more than 3 flashes per second; the reduced-flash setting replaces False Dawn's flash with a contracting ring.

## 6. Chronex — God of Time

**Question:** rhythm, not reflex. **Rig:** large humanoid with four arms: two animated by hand, two mechanical and code-driven. **Arena:** a stopped clock face 30 m wide whose hand sweeps the floor.

**Mechanic — Set Hours.** Chronex places attacks in time: a glyph shows where and on which beat a blow will land (beat = 40f, audible). Up to 5 are pending. The player can fight him while solving the pattern. Breaking a glyph with a heavy attack removes it.

| Phase | Health | Change |
|---|---|---|
| I | 100–65% | Single glyphs, slow sweeping clock hand |
| II | 65–30% | Glyphs combine with melee; Rewind |
| III | 30–0% | Beat accelerates to 32f; the hand reverses |

*Rewind* restores at most 6% of his health, once per phase, and is cancelled by dealing 80 stagger during its 90f cast. **Global time is never slowed for the player**, since that would damage control feel.

Signature attacks: *Toll* (T 48, 220, Clash, on the beat), *Second Hand* (T 30, 120 ×2, Normal), *Borrowed Minute* (T 60, 200, Unparryable area).

## 7. Orvath — God of Gravity

**Question:** fight from the air, control position. **Rig:** massive humanoid, 4.2 m, slow and few animations. **Arena:** floating slabs, 32 m, with low, normal and high gravity zones.

**Mechanic — Weight.** Zones scale gravity to ×0.4 or ×1.8 and are marked by drifting or sinking debris. Shockwaves cover the floor, so air time is the safe place. Orvath's core opens only above 3 m.

**Rejected idea:** walking on walls or rotating the arena. It would break camera, lock-on, animation and navigation, and causes motion sickness. World up stays constant.

| Phase | Health | Change |
|---|---|---|
| I | 100–60% | Shockwaves; learn the air route |
| II | 60–25% | Zones shift; pulls toward the edge |
| III | 25–0% | Slabs shrink to 20 m; repeated low gravity |

Falling costs 120 Vitality and returns Kael to a slab; it is never death.

Signature attacks: *Tide* (T 40, 150 floor wave, Unparryable), *Meteor Palm* (T 46, 280, Clash), *Collapse* (T 60, pull then 230, Unparryable, escape by air dash).

## 8. Vespera — Goddess of Memory

**Question:** beat your own habits. **Rig:** human, 2.0 m, shares Kael's skeleton so she can reuse his weapon animations. **Arena:** rooms from Kael's past, changed at phase transitions.

**Mechanic — Recollection.** The game counts the actions Kael lands. Vespera summons a memory of Kael that repeats his **three most used** actions with enemy-legal telegraphs. Varied players face a weak, scattered memory; repetitive players face a focused one. The boss therefore teaches the style system.

Implementation limit: memory attacks come from a whitelist of 18 converted actions with telegraphs of at least 24f. It is not a recording of the player and does not learn.

| Phase | Health | Change |
|---|---|---|
| I | 100–65% | Vespera alone; elegant spear duel |
| II | 65–30% | The memory joins; only one of them may hold an attack token |
| III | 30–0% | She becomes someone Kael lost; attacks slow and hesitate |

**Rejected idea:** hiding the interface or inverting controls as "memory loss". It breaks fairness rule 7.

Signature attacks: *Do You Remember* (T 32, 140 ×2, Normal), *Erasure* (T 50, 260, Unparryable), *Keepsake* (T 28, 160, Clash).

## 9. Mortheus — God of Death

**Question:** manage a debt. **Rig:** large humanoid, 3.4 m, robe hides the legs. **Arena:** a black shore whose tide rises and falls.

**Mechanic — Toll of the Shore.** Some attacks inflict **Debt**: part of the damage turns grey and is lost only if it is not repaid within 8 s by landing hits (each hit repays 15, heavies 40). Aggression heals, passivity kills. Debt can never exceed 400 and cannot be the killing blow on its own; it stops at 1 Vitality.

| Phase | Health | Change |
|---|---|---|
| I | 100–65% | Slow scythe, Debt introduced |
| II | 65–30% | Tide brings up to 4 shades; harvesting them repays Debt |
| III | 30–0% | Mortheus takes Debt too: his grey health is lost if Kael keeps the pressure up |

Signature attacks: *Last Call* (T 50, 300 as Debt, Unparryable), *Reaping Arc* (T 34, 180, Normal), *Quiet* (T 40, 220, Clash).

## 10. Aetherion — The First God

**Question:** use everything you took. **Rig:** human-proportioned, 2.4 m, three visual states on one skeleton. **Arena:** the First Throne, which loses its walls as the fight goes on.

**Mechanic — Reclamation.** Aetherion takes back one equipped essence for 20 s and uses it. Its icon moves visibly to his side. Hitting him with a **resonance** or performing a Sever returns it early. At most one essence is missing at any time.

| Phase | Health | Change |
|---|---|---|
| I — The Father | 100–75% | Calm, precise, unarmed |
| II — The Ruler | 75–45% | Reclamation; reworked signature attacks of the six gods, one at a time |
| III — The Hunger | 45–15% | Fast weapon duel, Reclamation limited to 10 s |
| IV — The Man | 15–0% | No powers on either side. A short, simple duel that ends the story |

Reused god attacks keep their original telegraphs, so mastery transfers. Phase IV uses 5 attacks and no essences.

Signature attacks: *Let There Be* (T 60, 320, Unparryable), *Inheritance* (T 30, 120 ×3, Normal), *First Word* (T 44, 280, Clash).

## 11. Secondary bosses

Each has 2 phases, 5–7 attacks, 120–150 s target fight time, about 50% of the health of the major boss in the same mission and 500–600 Resolve. They introduce a skill that the major boss then tests.

| Boss | Mission | Identity | Prepares for |
|---|---|---|---|
| **The Gilded Confessor** | 2 | A walking reliquary, 3 m, whose doors open to release light; vulnerable only from behind while it "listens" | Position and feints (Lumeria) |
| **The Ninth-Hour Warden** | 3 | A jailer who swings a bell. Each toll repeats his previous attack | Rhythm (Chronex) |
| **Khoum, the Tethered** | 4 | A beast chained to three anchors; breaking an anchor frees it to use new moves and opens a weak point | Position (Orvath) |
| **Ser Ilse Varn** | 5 | Kael's former captain, human size, fights with the same guard and parry rules as the player | Self-knowledge (Vespera) |
| **The Last Ferryman** | 6 | Fights from a moving barge; the long oar controls space, the lantern controls the shades | Tide and shades (Mortheus) |

Rigs: Confessor and Warden use the large humanoid; Ilse and the Ferryman the human one. Khoum is the only quadruped and the most expensive secondary boss; the fallback is a hunched large humanoid.

## 12. Regular enemies

| Archetype | Health | Poise | Role |
|---|---|---|---|
| Levy | 180 | 10 | Fodder, comes in groups |
| Shieldbearer | 300 | 30 | Guard; teaches guard crush |
| Lancer | 260 | 20 | Long thrusts, punishes straight retreat |
| Censer-Bearer | 220 | 15 | Ranged; priority target |
| Zealot (winged) | 200 | 12 | Aerial; teaches pursuit |
| Anvil | 750 | 80 | Heavy with armour |
| Chorister | 200 | 10 | Buffs others; never attacks alone |
| Wretch | 60 | 0 | Swarm of failed souls |

Health scales with the expected WeaponLevel of the mission, so hits-to-kill stays constant. Encounters use at most 8 active regular enemies.

## 13. Definition of done for one boss

1. Attack table passes the fairness linter.
2. Can be defeated without taking damage, demonstrated on video by a developer or tester.
3. Can be defeated without essences on Guardian.
4. All three archetype builds win (tested through boss replay, since some parts are unlocked after the boss).
5. Median attempts to first clear: 3–8 for major, 2–5 for secondary bosses, over at least 8 testers.
6. In at least 80% of deaths, testers can name what killed them and what they should have done.
7. Performance inside the budget in the worst phase.
