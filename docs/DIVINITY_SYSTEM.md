# GODSEVER — Divinity System

Status: Phase 0 draft for review. **Canonical for** Ichor, essences, resonances and the Devour/Temper choice.

## 1. Design intent

Killing a god gives Kael a new *verb*, not a stat. An essence must change how existing weapons, dashes and parries are used. Combinations are built from a small set of rules, so players can discover combinations the designers did not script.

## 2. Ichor

| Property | Value |
|---|---|
| Capacity | 100, upgradable to 150 |
| Per weapon hit | light 1, heavy 3, later hits of a multi-hit action 0.5 |
| Perfect dodge / perfect parry / Sever | 10 / 15 / 25 |
| Style multiplier | ×1.0–1.5, applied to weapon hits only |
| Out of combat | recovers to 30, no higher |

No passive regeneration in combat: Ichor is earned by fighting well.

**Expected income** in a boss fight: about 1.5–2 per second from hits at 45% uptime, plus about 1 per second from defence. Around 3 per second supports one average cast every 10 seconds. Phase 4 must verify this with telemetry.

## 3. Anatomy of an essence

Each essence provides exactly three things:

1. **Cast** — the active ability, bought with Ichor.
2. **Infusion** — for 45f after the cast, the next weapon hit gains a special property. Links essences to weapons.
3. **Trait** — a small passive that changes a dash, parry or aerial action while equipped. Links essences to movement and defence.

Slots: 2 at first, a third after Chronex. Essences are swapped at the Sanctuary or at shrines.

## 4. The six essences

| Essence | Source | Ichor | Cooldown | Target state applied |
|---|---|---|---|---|
| Wrath | Varkos | 30 | 14 s | `SUNDERED` 6 s: +15% stagger taken |
| Flash | Lumeria | 15 | 3 s | `TRACED` 4 s: Flash can return to it from any range up to 20 m |
| Fracture | Chronex | 35 | 16 s | `SLOWED` while inside the field |
| Singularity | Orvath | 30 | 12 s | `DRAWN` 2.5 s: pulled, juggle weight gain halved |
| Echo | Vespera | 25 | 10 s | `RECORDED` 5 s |
| Requiem | Mortheus | 40 | 18 s | `CURSED` 6 s |

### Wrath — combat amplification
- **Cast:** 8 s of +25% damage and +30% stagger.
- **Infusion:** next hit ignores armour and guard.
- **Trait:** a perfect parry applies `SUNDERED`.

### Flash — rapid movement
- **Cast:** blink up to 12 m to the target and strike (Pow 40), i-frames on frames 1–8. Restores the air dash. No target: blink 6 m in the input direction.
- **Infusion:** next hit lands from behind the target.
- **Trait:** a perfect dodge leaves a light trace; pressing Light within 30f returns to it.

### Fracture — time manipulation
- **Cast:** 5 m field for 4 s. Regular enemies and projectiles inside run at 40% speed, bosses at 75%.
- **Infusion:** next hit freezes a regular enemy for 60f; on bosses it adds 15 Resolve damage.
- **Trait:** the perfect dodge slow lasts 36f instead of 24f.

### Singularity — gravity manipulation
- **Cast:** 6 m well for 2.5 s that pulls light and medium enemies, on the ground or in the air. Heavy enemies and bosses are not moved; they take 60 stagger over its duration.
- **Infusion:** next hit launches light and medium enemies regardless of their armour.
- **Trait:** aerial lights hold height for 14f instead of 10f.

### Echo — delayed replication
- **Cast:** for 5 s, each weapon hit is repeated 72f later at the same place, at 35% Power and stagger. At most 12 echoes are pending.
- **Infusion:** next hit echoes twice.
- **Trait:** Riposte attacks always echo once.
- Echoes never create echoes, Ichor or style points.

### Requiem — cursed attacks
- **Cast:** for 6 s the target stores 30% of damage dealt to it, then bursts for the stored amount. Cap 400 × WeaponLevel.
- **Infusion:** next hit spreads `CURSED` to enemies within 4 m, sharing one cap.
- **Trait:** below 30% Vitality, light hits heal 3.
- Stored damage is taken *after* bonuses and is not multiplied again when it bursts.

## 5. Synergy rules

### 5.1 General rules
1. States coexist; each state holds only one instance per target and refreshes, never stacks.
2. All damage bonuses add together and share the +60% cap.
3. Effects caused by effects (echoes, bursts, wells) carry the `DERIVED` flag. `DERIVED` hits cannot apply states, grant Ichor, gain style or trigger further derived effects. This single rule prevents infinite loops.
4. Casting a *different* essence on a target that carries a state triggers that pair's **resonance**, once per 6 s per pair.

### 5.2 Resonances

Fifteen pairs, each composed from a fixed list of operations (`EXTEND`, `BURST`, `MOVE`, `REFUND`, `ADD_STAGGER`, `COPY`). No pair needs its own script or its own animation. The order of the two essences does not matter.

| Pair | Name | Effect | Operation |
|---|---|---|---|
| Wrath + Flash | Vanguard | Flash strike deals ×2 stagger | ADD_STAGGER |
| Wrath + Fracture | Stilled Fury | Wrath's timer pauses while Kael is in the field | EXTEND |
| Wrath + Singularity | Collapse | The well ends in a Pow 80 burst | BURST |
| Wrath + Echo | Twice-Told | Echoes gain Wrath's stagger bonus | ADD_STAGGER |
| Wrath + Requiem | Blood Debt | Requiem's cap rises 25% | EXTEND |
| Flash + Fracture | Between Seconds | Flash costs nothing inside the field, up to twice | REFUND |
| Flash + Singularity | Slingshot | Blinking into a well launches everything in it | MOVE |
| Flash + Echo | Afterimage | Flash's strike is echoed at full Power | COPY |
| Flash + Requiem | Pallbearer | Blinking away carries `CURSED` to the next target hit | COPY |
| Fracture + Singularity | Event Horizon | The well lasts as long as the field | EXTEND |
| Fracture + Echo | Stored Moment | Pending echoes wait and land together when the field ends | BURST |
| Fracture + Requiem | Slow Death | `CURSED` runs 3 s longer | EXTEND |
| Singularity + Echo | Orbit | Echoes land at the well's centre | MOVE |
| Singularity + Requiem | Mass Grave | Enemies in the well all become `CURSED`, sharing one cap | COPY |
| Echo + Requiem | Litany | Echo damage counts double toward stored damage | BURST |

*Litany* and *Twice-Told* modify already-derived damage. They must be implemented as modifiers on the state, not as new hits, to respect rule 3.

## 6. Devour or Temper

After each of the first six gods, Kael receives the essence and chooses how to bear it. **Both options are equally strong.** Each essence therefore has two variants that change one rule each:

| Essence | Devour (raw) | Temper (mortal) |
|---|---|---|
| Wrath | +35% damage but guard is disabled | Also grants flinch armour |
| Flash | Strike Pow 70, costs 20 | Second blink within 30f costs 5 |
| Fracture | Field follows Kael, 3 m | Field 7 m, stationary |
| Singularity | Pulls 9 m, but tugs Kael too | Kael can stand on the well as a platform |
| Echo | 50% Power, costs 40 Vitality | Echoes also repeat perfect parries |
| Requiem | Stores 45%, drains 60 Vitality | Burst heals 10% of its damage |

The variant can be changed at the Sanctuary at any time. The **first** choice is what the story remembers (Humanity, 0–6 Tempered), so builds are never locked by narrative.

### 6.1 A challenged assumption

The brief says every essence consumed increases power while threatening Kael's humanity. Tying that to *usage* would punish players for enjoying the signature mechanic. The cost is therefore carried by explicit choices, by Kael's appearance and by dialogue, never by a hidden penalty for casting.

## 7. Progression

- Each essence has 3 ranks bought with **Fragments** found in missions: rank 2 lowers the cooldown by 15%, rank 3 strengthens the infusion.
- Relics (2 slots, about 12 in total) adjust rules, for example "perfect parry refunds 2 s of cooldown". Relics may not add more than 10% damage each.
- Three archetypes must each be able to clear every boss, tested through boss replay because later essences and weapons are not available in the first missions: **Breaker** (Wrath, Singularity, Greatsword), **Weaver** (Echo, Fracture, Twin Blades), **Mourner** (Requiem, Flash, Scythe).

## 8. Restrictions

- Casting requires a hit or guard confirm when cancelling an attack (Combat Design §5.3).
- No essence may give more than 8 i-frames.
- Time slow on bosses never goes below 75% from essences, or 60% from perfect dodge. The strongest applies; they do not multiply.
- No boss is immune to an essence. Where the full effect would break a fight, a defined boss effect replaces it.

## 9. Balance guardrails (automated)

| Check | Limit |
|---|---|
| Best build versus median build, sustained dummy DPS | ≤ 1.35× |
| Any essence's share of all casts in playtests | 8–30% |
| Longest combo with no landing or decay | must end by juggle weight |
| Derived hits per second per target | ≤ 12 |

## 10. Data shape

Essences are `EssenceData` resources; resonances are `ResonanceData` rows. Schemas are in [TECHNICAL_ARCHITECTURE.md](TECHNICAL_ARCHITECTURE.md) §7. Adding a seventh essence must need one resource, one cast behaviour and six resonance rows, and no edits to existing essences.
