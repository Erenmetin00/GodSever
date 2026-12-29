# GODSEVER — Combat Design

Status: approved by the owner up to Phase 2 (movement, defence, core combat); the additions of Phase 3 (charge, plunge, weapon art, Sever, juggle weight, soft targeting, Defiance) are built but not yet approved; later systems are hypotheses. **This file is canonical for** universal combat rules, player numbers, inputs, cancels, defence, stagger, style and Curse Release. Weapon data lives in [WEAPON_DESIGN_BIBLE.md](WEAPON_DESIGN_BIBLE.md), essence data in [DIVINITY_SYSTEM.md](DIVINITY_SYSTEM.md), boss data in [BOSS_DESIGN_BIBLE.md](BOSS_DESIGN_BIBLE.md).

All numbers are *starting hypotheses*. None has been playtested. They exist so that Phase 2 can start with something coherent to tune.

## 1. Pillars

1. **Answer in the hands.** Every press produces a visible response or is buffered visibly. Dropped inputs are bugs.
2. **Expression over optimisation.** Several good answers to each situation; variety is rewarded by style and resources, never by raw damage.
3. **Defence is offence.** Perfect dodge and perfect parry feed the resource that powers essences.
4. **Honest danger.** Anything that hurts Kael was readable, had an answer, and can be explained afterwards.

## 2. Time units

- **Frame (f)** = 1/60 s. All combat data is authored in frames regardless of render rate or simulation tick rate.
- Frame ranges are **inclusive and 1-based**: "active 13–16" means the 13th to 16th frame of the action.
- `Total = Startup + Active + Recovery`.
- **Cancel** = first frame on which a following attack may begin. An attack with Cancel 22 therefore lasts 21 frames before the next one plays its frame 1. Finishers list `—`: they follow through to Total for attacks, but still obey the defensive cancel rules in §5.
- Every actor has its own combat clock. Hitstop and time slow scale that clock, never `Engine.time_scale`.

## 3. Inputs

All bindings are remappable. Triggers and chords have single-button alternatives (see [GAME_DESIGN_DOCUMENT.md](GAME_DESIGN_DOCUMENT.md) §9).

| Action | Gamepad (Xbox names) | Keyboard / mouse |
|---|---|---|
| Move / camera | LS / RS | WASD / mouse |
| Light | X | LMB |
| Heavy (hold = charge) | Y | RMB |
| Jump | A | Space |
| Dash (hold = sprint after dash) | B | Left Shift |
| Guard / Parry | LB | Left Ctrl or Mouse 4 |
| Weapon Art | RB | E |
| Next weapon | RT | Mouse wheel |
| Weapon slot 1 / 2 / 3 | D-pad left / up / right | 1 / 2 / 3 |
| Divine modifier | LT (hold) | not needed |
| Essence slot 1 / 2 / 3 | LT + X / Y / B | Q / R / C |
| Sever (execution) | LT + A | F |
| Curse Release | L3 + R3 | G |
| Lock on / switch target | R3 (fires on release or after 6f, so that L3 + R3 stays free) / flick RS | MMB or Tab / mouse flick |
| Salve (heal) | D-pad down | 4 |

**Directional inputs** have only two directions, *Toward* and *Back*, so they work on keys and sticks alike. With a lock they are relative to the target; without one, relative to Kael's facing at the moment of the press. A 60° half-angle cone counts. No motion inputs.

## 4. Movement numbers

| Property | Value |
|---|---|
| Run / sprint speed | 6.5 / 8.5 m/s |
| Ground acceleration / turn | full speed in 6f / 720°/s |
| Jump height, time to apex | 2.4 m, 0.36 s (rise gravity 37.0 m/s², launch speed 13.3 m/s) |
| Fall gravity multiplier | 1.25 |
| Double jump | 1, height 1.8 m |
| Coyote time / jump buffer | 6f / 8f |
| Ground dash | 20f total, 4.5 m, i-frames 2–9 |
| Air dash | 18f total, 4.0 m, i-frames 2–7; 1 per airtime, 2 after upgrade |

**Dash chaining replaces stamina.** Two dashes chain freely. A third started within 40f of the second still moves, but has *no* i-frames. The counter clears after 40f without a dash, or at once on a perfect dodge. Dashes are never refused, so this limits invulnerability without restricting movement. It is shown as a dimmed dash trail, not as a meter.

## 5. Action priority, buffering and cancels

### 5.1 Input buffer

- One slot per input family: attack (light, heavy, weapon art), defence (dash, guard), movement (jump, Salve), divine (essences, Sever, Curse Release) and weapon switch, each storing action, direction, timestamp and hold state.
- Windows: attack 10f, dash 8f, jump 8f, Salve 8f, guard 6f, essence 10f, weapon switch 12f. Accessibility can add up to 6f.
- On each tick the resolver takes the highest-priority *legal* entry; ties go to the newest. A consumed or expired entry is removed. Buffers keep aging in real time during hitstop, extended by the hitstop's length, so hitstop never eats an input.
- **Jump before landing:** a jump press that arrives when landing is at most 8f away waits for the ground and does not spend the double jump. If the ground does not come before the press expires, or Kael is slowed too much, the press becomes the double jump. A press is never lost. Does not apply during a dash.

### 5.2 Priority classes

| Priority | Class |
|---|---|
| 100 | Reaction (hit, knockdown, death) |
| 80 | Sever |
| 70 | Curse Release |
| 60 | Dash |
| 50 | Guard / Parry |
| 40 | Jump |
| 35 | Salve |
| 30 | Essence cast |
| 25 | Weapon Art |
| 20 | Attack |
| 0 | Locomotion |

Weapon switching is **not** an action; it is a state change applied at the next legal cancel point.

### 5.3 Cancel rules

Each attack carries one **commitment** tag.

| Tag | Dash / Guard | Jump | Essence / Weapon Art / attack |
|---|---|---|---|
| `FREE` (most lights, aerial lights) | any frame except Active | from Cancel | from Cancel |
| `FIRM` (heavies, launchers, arts) | startup until 4f before Active; then from Cancel (finishers: 8f after Active) | from Cancel, on hit only | from Cancel |
| `COMMIT` (full charges, plunges) | not until 8f after Active | no | from Cancel, or 8f after Active for finishers |

Restrictions that keep this from collapsing into mashing:

1. Active frames can never be cancelled. A hit must be thrown to be cancelled.
2. Essence casts may cancel an attack only after it has **hit or been guarded**. On whiff they wait for full recovery.
3. The same essence cannot cancel out of itself.
4. An attack cannot cancel into itself except through its string.
5. Launchers, unlike other `FIRM` attacks, may be jump cancelled as soon as they hit, before their Cancel frame. That starts aerial pursuit.

## 6. Offence

- **Strings:** light strings of 4 (5 for Twin Blades and Gauntlets). Pausing 14–30f after the Cancel frame of the second light changes the string to the weapon's *Pause* branch. Earlier presses go on with the string, later ones start it again.
- **Charge:** hold Heavy. Level 1 at 20f, level 2 at 45f. Level data are multipliers on the weapon's charged attack (×1.0 / ×1.6). The neutral heavy starts at once and turns into the hold if Heavy is still down after 20f; it releases by itself at 60f. The hold counts as the first 20f of the charged attack. One dash or jump carries the reached level along for up to 60f (*Carried Charge*); in the air the release waits for the ground. Directional heavies do not charge.
- **Launcher:** Back + Heavy on every weapon. Launch height 3.2 m. Jump cancel to pursue.
- **Aerial:** three-hit light string, plunge (Heavy in the air: holds height for its startup, then falls at 28 m/s; the last hit strikes around Kael on landing), air dash, essences. Each aerial light holds height for 10f.
- **Juggle weight:** each hit on an airborne target adds weight (light 8, heavy 18, launcher 25). The launching hit counts. At 100 the target drops and cannot be held or launched until it has *stood freely for 30f* without a break; touching the ground or standing for a single tick is not enough, otherwise launch and landing could repeat for ever. Hits that knock a lying enemy down again also add weight. Prevents infinites; the target visibly glows darker as it fills.
- **Switch-in:** switch, then attack within 12f, performs the new weapon's switch-in attack.
- **Riposte:** for 30f after a perfect dodge or perfect parry, the next attack halves its startup (rounded up) and gains +50% stagger. The clip starts later instead of playing faster.

### 6.1 Damage

```
damage = Power × WeaponLevel × ChargeMult × (1 + min(ΣBonus, 0.60)) × TargetState × (1 − Resist)
```

- `WeaponLevel` for levels 1–5: 1.00, 1.12, 1.25, 1.38, 1.50.
- `ΣBonus` adds essence, relic and Curse Release bonuses, hard-capped at +60%.
- `TargetState` is 1.25 on Broken targets, otherwise 1.0. No random criticals.
- `Resist` is 0 to 0.30, used rarely and always visibly.

### 6.2 Hitstop and impact

| Event | Hitstop (attacker and victim) | Camera | Rumble |
|---|---|---|---|
| Light hit | 3f | none | light |
| Later hits of a multi-hit action | 1f | none | none |
| Heavy hit | 6f | small kick | medium |
| Launcher | 7f | small kick up | medium |
| Perfect parry | 8f | 4% zoom | sharp |
| Sever | 14f | framed shot | strong |

A guarded hit has the hitstop of the hit. For the reward of a parry, the string finisher counts as heavy (6f) and the dash light as light (3f). (K-22)

Hitstop is local to the two actors. Hitting several targets uses the largest value once, never the sum. Everything here scales from 0 to 100% in settings.

## 7. Defence

### 7.1 Kael's durability

Vitality 1000, rising to 1300 through upgrades. Salve: 3 charges, heals 350, 48f animation with the heal on frame 30; dashing out earlier keeps the charge. Charges refill at checkpoints.

### 7.2 Perfect dodge

A dash is *perfect* if an attack would have connected on dash frames **2–7** (air dash: 2–6). Reward: +10 Ichor, Riposte, dash counter cleared, and the attacker's clock runs at 30% for 24f (bosses 60%). Proximity alone never triggers it; there must be a real hit that i-frames negated.

### 7.3 Guard and perfect parry

| Frames after press | Effect |
|---|---|
| 1–2 | Startup, vulnerable |
| 3–8 | **Perfect parry window** |
| 9+ while held | Guard: 30% damage passes through, no Ichor |
| Release | 16f recovery (0f after a successful parry) |

- Perfect parry: no damage, +15 Ichor, 40 Resolve damage to bosses, Riposte.
- Re-pressing within 20f of a failed parry shrinks the next window to 3–5, which stops mashing. The 20f count from the frame on which the window closed unused; frames 6–8 then already guard.
- There is no guard meter. Guard is limited by pass-through damage and by guard-breaking attacks.

### 7.4 Attack classes and the honest answer to each

| Class | Telegraph colour + shape | Dodge | Parry | Guard |
|---|---|---|---|---|
| Normal | none | yes | yes | yes |
| Crushing | amber, chevrons | yes | yes | breaks guard (40f stun) |
| Unparryable | crimson, spikes | yes | no | no |
| Clash | white, ring | yes | yes, with a large Resolve bonus (80) | breaks guard |

Colour is always paired with a shape and a sound.

### 7.5 Fairness rules (binding on all enemies and bosses)

1. First hit of any attack telegraphs for at least **24f**; Unparryable and off-screen attacks at least **36f**.
2. No single hit exceeds **350** damage on Guardian (standard) difficulty.
3. No sequence exceeds **700** damage without a gap in which Kael can act.
4. After 2 hits taken within 60f, Kael is immune for 30f.
5. Every attack has at least one answer that needs no essence.
6. At most **2** enemies hold an attack token at once on Guardian. Off-screen enemies cannot start melee attacks; "off-screen" means outside the horizontal view cone.
7. No input inversion, no hidden health bars, no damage from geometry the camera cannot show.

### 7.6 Hit reactions

Flinch 14f, Stumble 24f, Knockdown 40f (tech roll from 12f). Damage never triggers a reaction above the class of the attack.

## 8. Enemy stagger, armour and guard

- **Poise** (regular enemies): each hit subtracts stagger. At 0 the enemy flinches and Poise refills. Attacks may grant temporary armour that must be exceeded.
- **Guard value** (shielded enemies): depletes with stagger ×1, ×2 from `GUARD_CRUSH` attacks. At 0 the guard breaks for 90f.
- **Resolve** (bosses): a visible gauge of 800–1000 for major and 500–600 for secondary bosses. Emptying it makes the boss **Broken** for 300f. After 240f without taking Resolve damage it recovers 5% per second. It is locked for 600f after a Broken state ends, preventing chain breaks.
- Regular enemies become Broken at 20% health or on guard break. At 20% health they fight on, during a guard break they do not. Dummies never become Broken.

### 8.1 Expected rhythm on a boss

Assumed first-clear uptime 45%. Weapon stagger about 20/s while attacking gives 9/s; roughly six perfect parries per minute give 4/s. At 13/s an 800 gauge breaks about once a minute. The Phase 6 slice must measure this assumption.

## 9. Sever (executions)

Available on Broken targets within 3 m. Kael is invulnerable throughout.

- Regular enemies: kill. +25 Ichor. 75f, the victim dies on frame 45. On the ground only, within 60° to either side and 1.5 m of height, the locked target first; it follows the cancel rule of weapon arts.
- Bosses: 5% of maximum health, +25 Ichor, ends the Broken state. **Choice:** Sever immediately for safety and Ichor, or spend the window on a combo for more damage and sever late.
- Length 60–90f for regular enemies, up to 150f for bosses; skippable after 30f.
- One animation per weapon for medium humanoids, plus one bespoke Sever per boss.

## 10. Defiance (style ranking)

Ranks: **Bound → Restless → Defiant → Unchained → Heretic → Godsever**.

| Rank | Points | Decay per s | Ichor gain |
|---|---|---|---|
| Bound | 0 | 0 | ×1.0 |
| Restless | 150 | 10 | ×1.1 |
| Defiant | 350 | 15 | ×1.2 |
| Unchained | 600 | 20 | ×1.3 |
| Heretic | 900 | 28 | ×1.4 |
| Godsever | 1300 | 36 | ×1.5 |

- Points per action: light 10, heavy 20, launcher 25, aerial 15, weapon art 30, essence 35, switch-in 30, perfect dodge 40, perfect parry 50, Sever 60, resonance 50.
- **Freshness:** multiplier by occurrences among the last 8 actions: first 1.0, second 0.6, third 0.3, more 0.1.
- An action counts once, when it first connects. A perfect dodge or parry counts once per enemy attack, not per negated hit (K-23).
- A rank just reached does not decay for 120f. Points stop at 1500.
- Being hit: drop one rank to its threshold. A hit absorbed by a weapon art changes nothing. Guarding: no gain, no loss.
- Decay pauses while no enemy is attackable (within 25 m), so boss transitions do not punish.
- Rank gives resources and mission grades, **never damage**. A damage bonus would make strong players' fights shorter and hide poor balance.

## 11. Curse Release

- **Curse gauge** 0–100. Fills by 0.3 per Ichor spent and by damage taken ÷ 20. Usable from 50.
- Active until empty, draining 100 in 12 s. Can be ended early.
- Effects: +20% damage (inside the 60% cap), essence costs halved, `FIRM` attacks gain hyper armour, light hits heal 4.
- On activation: 24f invulnerable burst that interrupts regular enemies and deals 60 Resolve damage. If triggered while in hitstun it costs an extra 25 Curse and acts as an escape.
- One unique finisher, **Severance**, consumes everything left: Power 200 to 500, scaled by gauge.
- Scope limit: Curse Release does not replace weapon movesets. It adds 3 animations plus shader and VFX layers.

## 12. Camera and targeting

- Orbit camera, default 4.2 m, 70° vertical FOV (55–90). Pulls to 6.5 m for bosses.
- Soft targeting: attacks turn Kael up to 60° toward the best target in 6 m, scored by input direction 50%, distance 30%, screen centrality 20%.
- Hard lock: frames both actors, never rolls, allows 20% manual offset. Breaks beyond 25 m or after 90f occluded. On kill it moves to a target at most 60° from the view and 12 m away, turning for at least 20f, otherwise it ends (option to disable).
- Aerial combat widens to keep the ground shadow visible.

## 13. Difficulty

| | Pilgrim | Guardian (standard) | Heretic |
|---|---|---|---|
| Damage taken | ×0.6 | ×1.0 | ×1.3 |
| Enemy health | ×0.9 | ×1.0 | ×1.1 |
| Attack tokens | 1 | 2 | 3 |
| Perfect windows | +3f | base | base |
| Boss patterns | reduced set | full | full plus variants |

On Heretic the single-hit cap is 350 × 1.3 = 455. Telegraph minimums never shrink.

## 14. What must be proven, and where

| Hypothesis | Proven in |
|---|---|
| 60 Hz simulation feels responsive at high refresh rates | Phase 1 |
| Cancel tags allow expression without mashing | Phase 2–3 |
| No-stamina dash chain rule is understood without a tutorial | Phase 3 |
| 45% uptime and one break per minute | Phase 6 |
| Two directions plus pause strings give enough depth | Phase 3, Phase 6 |
