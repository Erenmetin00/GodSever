# GODSEVER — Art Direction

Status: Phase 0 draft for review. No concept art exists yet; this is a written brief for it.

## 1. The look in one sentence

**A cathedral run as a factory:** sacred beauty from a distance, machinery and wear up close.

## 2. Principles

1. **Readable first.** At combat speed only silhouette, value and motion count. Detail never competes with a telegraph.
2. **Three values.** Dark ground, medium figures, bright danger. The scene must work in greyscale.
3. **Divinity is material.** Ichor is a thick, pale gold fluid that leaves stains, not a glow without source.
4. **Damage tells.** Every god visibly breaks: cracks, lost masks, spilled light. Phases can be recognised without interface.
5. **Semi-realistic means:** real proportions and materials, simplified shapes, no skin pores. It is the most expensive style for a small team, so faces and cloth are reduced by design (§5).

## 3. Colour

| Use | Colour | Hex |
|---|---|---|
| World base | cold stone, soot | `#1C1F26`, `#3A3D45` |
| Heaven | bone, faded gold | `#D9CFB8`, `#B08D4A` |
| Kael and the Seal | dark violet-red | `#7A1F3D` |
| Ichor | pale gold | `#F2D98B` |
| Crushing | amber plus chevrons | `#FFA31A` |
| Unparryable | crimson plus spikes | `#FF2B3A` |
| Clash | white plus ring | `#FFFFFF` |

The three danger colours are **reserved**: no environment, costume or player effect uses them at high brightness. The Seal is darker and duller than Unparryable crimson, and Ichor paler than Crushing amber; both pairs are tested in colour-blind simulation.

| Essence | Colour | Shape language |
|---|---|---|
| Wrath | rust `#A8461F` | jagged, upward |
| Flash | pale cyan `#BFEFFF` | straight lines |
| Fracture | verdigris `#4FA08B` | broken circles |
| Singularity | indigo `#4B3FA8` | inward curves |
| Echo | lilac `#B79AD9` | offset outlines |
| Requiem | ash green `#7D8C5C` | falling threads |

## 4. Places

| Place | Idea | Light |
|---|---|---|
| Sanctuary | Inside of a hollow reliquary, lived in and warm | Candle and forge |
| 1 Fields of Muster | Endless parade ground, army of empty armour | Red evening dust |
| 2 Radiant Cathedral | Beauty as persuasion | Hard shafts of light |
| 3 Stilled Hours | Stopped clockwork, hanging dust and debris | Frozen noon |
| 4 Hanging Reach | Architecture torn upward | Storm from below |
| 5 Borrowed Rooms | Homes put together wrongly | Household lamps |
| 6 Quiet Shore | Black sand, still water, names on stones | Overcast, almost monochrome |
| 7 First Throne | All earlier styles in their original form | White, then none |

## 5. Characters

- **Kael:** 1.85 m, worn gatewarden's coat with one bare arm carrying the Seal. Asymmetric silhouette. A half mask covers the lower face in combat, which removes most lip movement. The Seal spreads by Humanity stage.
- **Gods:** masked, veiled or faceless until their last phase. Fits the story (they are parts, not persons) and avoids six costly faces.
- **Size:** at most 4.2 m, so that camera, animation and melee remain workable.
- **Silhouette test:** every enemy and boss must be named correctly in black at 64 px height.

| Boss | Silhouette | Material |
|---|---|---|
| Varkos | Block with a tall standard | Scarred iron, banners |
| Lumeria | Narrow column with halo of lances | Glass, bone, thin gold |
| Chronex | Four arms around a hollow torso | Verdigris bronze |
| Orvath | Wide shoulders, floating core | Rock, dense metal |
| Vespera | Human, trailing cloth like paper | Paper, ink, porcelain |
| Mortheus | Tall hood, very long arms | Wet wool, driftwood |
| Aetherion | Simple human figure | Unfinished marble that flakes away |

## 6. Effects

- Three parts per effect: anticipation, impact (1–3f, brightest), residue. The impact frame must not hide the enemy's silhouette.
- Weapon trails follow the real weapon path. Wrong trails destroy trust in hitboxes.
- Player effects stay under 60% of the brightness of telegraphs.
- Accessibility limits: at most 3 flashes per second, everything reducible.

## 7. Interface

Thin lines, engraved numbers, bone on soot. Title typeface and text typeface under an open licence (e.g. SIL OFL), chosen in Phase 6 and recorded in the register. The full Turkish character set (ğ, ş, ı, İ) is a selection criterion because of open decision O-07.

## 8. Quality levels

| Level | Meaning | Use |
|---|---|---|
| G0 | Basic geometry | Phases 1–2 |
| G1 | Readable proxies with correct size and silhouette | Phases 3–6 |
| G2 | Final model and textures, base animation | from Phase 7 |
| G3 | Polished and approved | release |

**Programmatically generated geometry is G0 or G1 by definition**, no matter how good it looks in a screenshot. Only a person with artistic responsibility may approve G2 and G3.

## 9. Benchmark

Before mass production, one 10×10 m corner of the Fields of Muster and one finished figure are taken to G3. All later assets are compared with it, side by side, in the same light.
