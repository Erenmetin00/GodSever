# GODSEVER — Weapon Design Bible

Status: Phase 0 draft for review. **Canonical for** weapon roles, action lists, frame data and mastery. Universal rules (cancels, charge timing, launchers, Riposte) are in [COMBAT_DESIGN.md](COMBAT_DESIGN.md).

## 1. Shared structure

Every weapon fills the same **action slots**, so animation work, tutorials and code are shared while behaviour differs.

| Slot | Input | Purpose |
|---|---|---|
| L1–L4 (L5) | Light ×n | String |
| PL | Light, Light, pause, Light | Pause branch |
| H | Heavy | Neutral heavy |
| HC | Hold Heavy | Charged; ChargeMult ×1.0 at level 1, ×1.6 at level 2 |
| TH | Toward + Heavy | Gap closer |
| BH | Back + Heavy | Launcher |
| DL | Light during dash | Dash attack |
| AL1–AL3 | Light in air | Aerial string |
| AH | Heavy in air | Plunge |
| WA | Weapon Art | Signature mechanic |
| SW | Switch + attack | Switch-in |

**Committed scope: 98 actions** (16 for four-light weapons, 17 for five-light ones). This sits at the low end of the 15–25 target on purpose: each action needs its own animation, hit data, sound, VFX and tuning. Up to 4 more per weapon are stretch goals, considered only after all six weapons pass their quality bar.

Loadout: 3 weapon slots (the third unlocks in Mission 3). Weapons change only at the Sanctuary or at shrines.

### 1.1 Reading the tables

S / A / R = startup, active and recovery frames. C = Cancel frame. Pow = Power summed over all hits. Stg = stagger. Tag = commitment. For HC, S is the shortest release from a level 1 charge (20f hold plus the swing).

### 1.2 Balance rule

`String DPS = ΣPow(L) ÷ ((Σ(C − 1) of all but the last light + Total of the last) ÷ 60)` must land in **100–125**. It is C − 1 because the next light already plays its first frame *on* the Cancel frame (Combat Design §2). Hitstop is not included. Position in the band is the price of a role: reach, area and safety cost damage. String stagger, calculated the same way, runs from 17.5 to 25.3 per second and averages about 21.6; the Greatsword must stay highest. **Open:** by this counting the Gauntlets (25.3) are slightly above the Greatsword (25.0), see K-29.

| Weapon | Role | String DPS | Reach | Strength | Weakness |
|---|---|---|---|---|---|
| Greatsword | Stagger, big punish | 125 | 3.2 m | Resolve damage, armour | Slow startup |
| Twin Blades | Ichor engine, mobility | 120 | 1.9 m | Hit count, cancels | Low stagger, short reach |
| Scythe | Crowd control | 114 | 3.6 m arc | Area, gathering | Weak at point-blank |
| Gauntlets | Close pressure, parry | 123 | 1.5 m | Fast stagger, guard crush | Shortest reach |
| Chainblade | Range, repositioning | 107 | 6.0 m | Control of distance | Lowest damage |
| Spear | Precision, air | 124 | 4.0 m tip | Sweet spot, safe pokes | Narrow, poor vs groups |

## 2. Greatsword — "Oathbreaker" (starting weapon)

**Mechanic: Carried Charge.** A charge survives one dash or one jump, so Kael can charge, evade and release. **Movement:** heavy steps, 0.9–1.6 m per light. Light hits gain armour against flinch from L3.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| GS-L1 | Oath Cut | 12 | 4 | 22 | 22 | 44 | 8 | FREE | |
| GS-L2 | Return Cut | 11 | 4 | 22 | 21 | 46 | 8 | FREE | |
| GS-L3 | Shoulder Rise | 13 | 5 | 24 | 24 | 54 | 10 | FREE | flinch armour |
| GS-L4 | Verdict | 18 | 6 | 32 | — | 106 | 24 | FIRM | ground bounce |
| GS-PL | Turning Weight | 16 | 10 | 28 | 32 | 84 | 18 | FIRM | 360° |
| GS-H | Cleave | 20 | 5 | 28 | 32 | 82 | 20 | FIRM | |
| GS-HC | Condemn | 38 | 5 | 34 | — | 150 | 36 | COMMIT | GUARD_CRUSH |
| GS-TH | Breach | 18 | 6 | 28 | 32 | 74 | 20 | FIRM | 5 m advance |
| GS-BH | Uprising | 15 | 5 | 28 | 26 | 58 | 14 | FIRM | launcher |
| GS-DL | Drag Slash | 9 | 5 | 24 | 22 | 48 | 10 | FREE | |
| GS-AL1 | Sky Oath 1 | 9 | 4 | 18 | 18 | 34 | 6 | FREE | |
| GS-AL2 | Sky Oath 2 | 9 | 4 | 18 | 18 | 36 | 6 | FREE | |
| GS-AL3 | Sky Oath 3 | 12 | 5 | 24 | — | 60 | 12 | FIRM | knocks down |
| GS-AH | Fallen Star | 14 | 8 | 30 | — | 92 | 26 | COMMIT | plunge |
| GS-WA | Immovable | 6 | 20 | 24 | 34 | 70 | 26 | COMMIT | absorbs 1 hit at 50% damage, then strikes |
| GS-SW | Burial | 14 | 5 | 26 | 28 | 66 | 20 | FIRM | |

## 3. Twin Blades — "Sparrow and Shrike" (Mission 1)

**Mechanic: Tempo.** Each hit from an action not used in the last three adds 1 Tempo, up to 5. Tempo is lost after 180f without a hit. At 5, the Weapon Art becomes *Murmuration* (Pow ×1.8, 8 hits). **Movement:** 1.0–2.2 m per light, can pass through small enemies.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| TB-L1 | Peck | 5 | 3 | 12 | 11 | 21 | 3 | FREE | |
| TB-L2 | Cross Peck | 5 | 3 | 12 | 11 | 21 | 3 | FREE | |
| TB-L3 | Twin Fold | 6 | 4 | 14 | 13 | 28 | 4 | FREE | 2 hits |
| TB-L4 | Wing Turn | 6 | 3 | 14 | 12 | 24 | 4 | FREE | |
| TB-L5 | Shrike's Larder | 9 | 6 | 24 | — | 70 | 14 | FIRM | 3 hits |
| TB-PL | Flurry | 8 | 18 | 18 | 32 | 66 | 8 | FREE | 6 hits |
| TB-H | Scissor | 12 | 4 | 18 | 20 | 46 | 9 | FIRM | |
| TB-HC | Pinion | 30 | 6 | 24 | — | 96 | 18 | FIRM | 4 hits |
| TB-TH | Swoop | 10 | 6 | 18 | 20 | 44 | 8 | FIRM | passes behind target |
| TB-BH | Updraft | 9 | 5 | 20 | 18 | 36 | 8 | FIRM | launcher, Kael rises too |
| TB-DL | Skim | 5 | 4 | 14 | 13 | 26 | 4 | FREE | |
| TB-AL1 | Flutter 1 | 5 | 3 | 11 | 11 | 18 | 3 | FREE | |
| TB-AL2 | Flutter 2 | 5 | 3 | 11 | 11 | 18 | 3 | FREE | |
| TB-AL3 | Flutter 3 | 7 | 8 | 18 | 24 | 40 | 6 | FREE | 4 hits |
| TB-AH | Stoop | 10 | 6 | 20 | — | 52 | 12 | COMMIT | plunge |
| TB-WA | Scatter | 8 | 12 | 18 | 26 | 54 | 8 | FIRM | 4 hits, 3 m retreat |
| TB-SW | Two Birds | 7 | 6 | 16 | 18 | 40 | 6 | FREE | 2 hits |

## 4. Spear — "Long Mercy" (Mission 2)

**Mechanic: Point.** Hits with the outer 30% of the reach deal +20% Power and mark the hit with a distinct sound. **Weapon Art, Vault:** Kael plants the spear and springs over the target into the air; the plant itself hits. **Movement:** small steps, best retreating pokes.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| SP-L1 | Probe | 7 | 3 | 15 | 14 | 26 | 4 | FREE | |
| SP-L2 | Probe Low | 7 | 3 | 15 | 14 | 27 | 4 | FREE | |
| SP-L3 | Stitching | 8 | 6 | 17 | 18 | 38 | 6 | FREE | 3 hits |
| SP-L4 | Mercy | 12 | 4 | 26 | — | 84 | 18 | FIRM | pierces |
| SP-PL | Wide Mercy | 13 | 6 | 22 | 26 | 58 | 12 | FIRM | sweep |
| SP-H | Drive | 14 | 4 | 22 | 24 | 60 | 13 | FIRM | |
| SP-HC | Horizon | 34 | 5 | 28 | — | 120 | 24 | COMMIT | 9 m thrust |
| SP-TH | Lunge | 13 | 5 | 24 | 26 | 58 | 13 | FIRM | 6 m advance |
| SP-BH | Hoist | 12 | 5 | 24 | 22 | 44 | 10 | FIRM | launcher |
| SP-DL | Passing Thrust | 6 | 4 | 18 | 16 | 34 | 6 | FREE | |
| SP-AL1 | Hawk 1 | 6 | 3 | 14 | 13 | 24 | 4 | FREE | |
| SP-AL2 | Hawk 2 | 6 | 3 | 14 | 13 | 25 | 4 | FREE | |
| SP-AL3 | Hawk 3 | 9 | 8 | 20 | 28 | 52 | 8 | FREE | 4 hits, sustains height |
| SP-AH | Nail | 12 | 8 | 26 | — | 74 | 18 | COMMIT | plunge |
| SP-WA | Vault | 8 | 5 | 20 | 18 | 36 | 10 | FIRM | goes airborne |
| SP-SW | Thrown Mercy | 10 | 6 | 20 | 22 | 46 | 9 | FIRM | 8 m, returns |

## 5. Gauntlets — "Penance" (Mission 3)

**Mechanic: Perfected Blow.** Pressing the next attack within ±3f of impact gives that next attack +25% stagger and a deeper sound. Missing the timing costs nothing. **Weapon Art, Rebuke:** a parry that starts at frame 1 but covers melee only. **Movement:** stays on target; lights track up to 2 m.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| GA-L1 | Jab | 4 | 3 | 11 | 9 | 16 | 3 | FREE | |
| GA-L2 | Cross | 4 | 3 | 11 | 9 | 16 | 3 | FREE | |
| GA-L3 | Hook | 5 | 3 | 12 | 11 | 20 | 4 | FREE | |
| GA-L4 | Body Blow | 6 | 4 | 14 | 13 | 26 | 5 | FREE | |
| GA-L5 | Absolution | 10 | 4 | 24 | — | 78 | 17 | FIRM | wall splat |
| GA-PL | Kidney, Kidney, Jaw | 7 | 14 | 16 | 27 | 58 | 14 | FREE | 3 hits |
| GA-H | Straight | 13 | 4 | 20 | 22 | 56 | 16 | FIRM | GUARD_CRUSH |
| GA-HC | Bell Ringer | 32 | 4 | 28 | — | 112 | 34 | COMMIT | GUARD_CRUSH |
| GA-TH | Shoulder Charge | 11 | 8 | 20 | 25 | 48 | 16 | FIRM | armour, 4 m |
| GA-BH | Rising Knee | 8 | 4 | 22 | 17 | 38 | 11 | FIRM | launcher |
| GA-DL | Sliding Elbow | 5 | 4 | 16 | 14 | 28 | 7 | FREE | |
| GA-AL1 | Air Jab | 4 | 3 | 11 | 10 | 16 | 4 | FREE | |
| GA-AL2 | Air Cross | 4 | 3 | 11 | 10 | 16 | 4 | FREE | |
| GA-AL3 | Hammer Fist | 9 | 4 | 20 | — | 46 | 12 | FIRM | knocks down |
| GA-AH | Kneel | 12 | 6 | 24 | — | 70 | 22 | COMMIT | plunge |
| GA-WA | Rebuke | 1 | 10 | 22 | 24 | 44 | 20 | COMMIT | parry stance |
| GA-SW | Entry | 7 | 4 | 18 | 16 | 38 | 12 | FIRM | |

## 6. Chainblade — "Leash of Saints" (Mission 4)

**Mechanic: Tether.** The Weapon Art hooks a target for 240f. While tethered, Light reels Kael to the target and Heavy reels light enemies to Kael. Heavy targets and bosses never move; there Heavy instead wrenches for 20 stagger. **Movement:** fights from 4–6 m; the best tool for changing targets.

The chain is a procedural spline with authored key poses, never a physics rope: rope simulation would make reach unpredictable.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| CB-L1 | Lash | 9 | 5 | 18 | 18 | 30 | 4 | FREE | |
| CB-L2 | Back Lash | 9 | 5 | 18 | 18 | 31 | 4 | FREE | |
| CB-L3 | Coil | 11 | 7 | 20 | 22 | 38 | 6 | FREE | 2 hits |
| CB-L4 | Saint's Fall | 14 | 6 | 28 | — | 84 | 16 | FIRM | overhead line |
| CB-PL | Halo | 14 | 16 | 22 | 34 | 64 | 10 | FIRM | 360°, 3 hits |
| CB-H | Hook Shot | 16 | 5 | 22 | 26 | 54 | 11 | FIRM | 7 m line |
| CB-HC | Gallows | 36 | 8 | 28 | — | 116 | 22 | COMMIT | 7 m area |
| CB-TH | Reel Slash | 15 | 8 | 20 | 28 | 52 | 9 | FIRM | pulls Kael 7 m |
| CB-BH | Heave | 14 | 6 | 24 | 25 | 42 | 9 | FIRM | launcher at 5 m |
| CB-DL | Trailing Cut | 7 | 6 | 18 | 18 | 32 | 5 | FREE | |
| CB-AL1 | Sky Lash 1 | 8 | 4 | 16 | 16 | 25 | 4 | FREE | |
| CB-AL2 | Sky Lash 2 | 8 | 4 | 16 | 16 | 26 | 4 | FREE | |
| CB-AL3 | Sky Coil | 10 | 10 | 20 | 28 | 48 | 7 | FREE | 3 hits |
| CB-AH | Anchor | 14 | 8 | 26 | — | 68 | 16 | COMMIT | pulls Kael down |
| CB-WA | Tether | 10 | 6 | 16 | 20 | 14 | 4 | FIRM | hook, 9 m |
| CB-SW | Whipcrack | 9 | 5 | 20 | 20 | 40 | 8 | FIRM | pulls light enemies |

## 7. Scythe — "Last Harvest" (Mission 5)

**Mechanic: Reap.** Every hit ties a soul thread to the target, up to 3 per target and 5 targets. The Weapon Art harvests every thread at once: Pow 24 each, light enemies are dragged inward. **Movement:** circling steps that carry Kael around targets. The blade's inner 1 m deals −20% Power.

| ID | Action | S | A | R | C | Pow | Stg | Tag | Notes |
|---|---|---|---|---|---|---|---|---|---|
| SC-L1 | Sweep | 10 | 5 | 20 | 20 | 36 | 5 | FREE | |
| SC-L2 | Counter Sweep | 10 | 5 | 20 | 20 | 38 | 5 | FREE | |
| SC-L3 | Low Reap | 12 | 6 | 22 | 23 | 44 | 7 | FREE | |
| SC-L4 | Full Moon | 15 | 8 | 30 | — | 96 | 18 | FIRM | 360° |
| SC-PL | Threshing | 14 | 20 | 24 | 38 | 78 | 12 | FIRM | 4 hits |
| SC-H | Hook and Drag | 17 | 6 | 24 | 29 | 62 | 13 | FIRM | drags inward |
| SC-HC | Eclipse | 38 | 10 | 30 | — | 128 | 24 | COMMIT | 5 m area |
| SC-TH | Gliding Reap | 15 | 10 | 22 | 30 | 60 | 10 | FIRM | 5 m |
| SC-BH | Uproot | 13 | 6 | 26 | 25 | 48 | 10 | FIRM | wide launcher |
| SC-DL | Passing Sickle | 8 | 6 | 20 | 19 | 38 | 6 | FREE | |
| SC-AL1 | Crescent 1 | 8 | 5 | 16 | 17 | 29 | 4 | FREE | |
| SC-AL2 | Crescent 2 | 8 | 5 | 16 | 17 | 30 | 4 | FREE | |
| SC-AL3 | Wheel | 10 | 14 | 20 | 32 | 56 | 8 | FREE | 4 hits |
| SC-AH | Guillotine | 14 | 8 | 28 | — | 80 | 20 | COMMIT | plunge |
| SC-WA | Harvest | 12 | 6 | 22 | 26 | 24 | 8 | FIRM | per thread, see above |
| SC-SW | Turning Season | 11 | 8 | 22 | 26 | 52 | 8 | FIRM | 360° |

## 8. Mastery

Each weapon has 5 ranks. Ranks come from varied use (style points earned with that weapon) plus one short training challenge per rank, so grinding one string does not work.

| Rank | Unlock |
|---|---|
| 1 | L string, H, BH, DL, AL string, SW |
| 2 | HC, TH, AH |
| 3 | WA |
| 4 | PL |
| 5 | Mastery modifier: a choice of two passive changes to the weapon's mechanic |

Rank 2 should arrive within one mission, rank 3 within two. The starting Greatsword begins at rank 2. Every weapon's full moveset can be tried in the training arena at any rank.

Mastery modifiers (choose one, swap freely at the forge):

| Weapon | Option A | Option B |
|---|---|---|
| Greatsword | Charge survives two dashes | Immovable absorbs two hits |
| Twin Blades | Tempo decays to 2, not 0 | Murmuration can be aimed upward to launch |
| Spear | Point zone grows to 45% | Vault resets the air dash |
| Gauntlets | Perfected Blow also gives +1 Ichor | Rebuke covers projectiles |
| Chainblade | Tether lasts 420f | Reeling grants 6 i-frames |
| Scythe | 4 threads per target | Harvest returns 1 Ichor per thread |

## 9. Upgrades

Weapon level 1–5 costs Votive Iron. Levels are **shared across all weapons**: a separate level per weapon would punish experimenting, which contradicts pillar 2 of combat. Expected level per mission is in [BOSS_DESIGN_BIBLE.md](BOSS_DESIGN_BIBLE.md) §3.

## 10. Definition of done for one weapon

1. All committed actions exist with final timing, passing the frame data linter.
2. String DPS inside 100–125, verified by an automated training-dummy test.
3. Each action has its own swing sound, hit sound and trail settings.
4. In blind tests, at least 6 of 8 players describe the intended role unprompted.
5. A combo using at least three slots exists that no other weapon can perform.
