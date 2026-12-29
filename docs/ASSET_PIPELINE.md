# GODSEVER — Asset Pipeline

Status: Phase 0 draft for review. The Blender 5.3 → Godot 4.7.2 route was tested in Phase 1 with a simple skinned, animated figure (`tests/integration/pipeline`). Real characters have not been tested.

## 1. Who can make what

This is the most important table for planning.

| Asset | By program or AI assistance | Needs an artist, a licence or manual work |
|---|---|---|
| Test rooms, collision meshes, proxies | Yes, to G1 | — |
| Modular architecture | Layout, variants, UV helpers | Hero shapes, final surface, composition |
| Props | Simple hard-surface pieces | Anything organic or recognisable |
| Characters and bosses | Proportion proxies | **Sculpt, retopology, final look** |
| Rigging | Control rig scripts, naming, checks | Skin weights, deformation correction |
| **Combat animation** | Blocking, retargeting, clean-up scripts, path baking | **Timing, weight, poses. Decides the quality of the game** |
| Materials | Shaders, procedural masks, packing | Hand-painted detail, artistic judgement |
| VFX | Particle systems, shaders | Timing, hand-drawn flipbooks, final judgement |
| Sound effects | Cutting, layering, normalisation | Recording or licensed libraries, mixing |
| Music, voices | Integration | **Composer, actors** |
| Lighting | Setup, bake, checks | Mood and guidance |

Generative AI for final art, voice or music is **not planned**. It would raise questions of rights, store disclosure and originality; any change needs a decision log entry.

## 2. Sources and folders

```
D:\GodSever-Source\            separate from the Godot project, own backup
├─ characters\kael\  model\ rig\ anim\ textures\
├─ bosses\<name>\   enemies\   weapons\   environments\<kit>\
├─ audio\  vfx\  ui\
└─ reference\                  never shipped, never copied into the game
```

C: has 26 GB free, so sources and builds do not go there. **One disk is not a backup**; a second location is needed before Phase 7.

Path: source → export to `assets/` (glTF binary, `.glb`) → import with saved presets → wrapper scene in `scenes/`. Nobody edits imported scenes directly. Direct `.blend` import is not used, so the project opens without Blender.

## 3. Names

| Type | Pattern | Example |
|---|---|---|
| Static mesh | `SM_<kit>_<piece>_<variant>` | `SM_muster_pillar_a` |
| Skinned mesh | `SK_<character>` | `SK_varkos` |
| Collision | Godot import suffix `-col`, `-convcol` | `pillar-convcol` |
| Texture | `T_<set>_<BC/N/ORM/E>` | `T_kael_coat_ORM` |
| Material | `M_<name>` / instance `MI_` | `M_stone_master` |
| Animation | `<rig>_<group>_<action>[_<variant>]` | `kael_gs_l1`, `varkos_vk01` |
| Sound | `sfx_<group>_<event>_<nn>` | `sfx_gs_hit_03` |
| Effect | `VFX_<class>_<name>` | `VFX_M_parry` |

Animation groups for Kael: `loco`, `air`, `dash`, `def`, `react`, `gs`, `tb`, `sp`, `ga`, `cb`, `sc`, `div`, `sever`, `cine`. Suffix `_loop` for loops.

## 4. Scale and axes

1 unit = 1 m. Kael 1.85 m. Apply all transforms before export. Origin between the feet. Figures look along **+Z in Godot** (the engine's import convention for models), while gameplay "forward" of nodes is −Z; the wrapper scene contains the rotation exactly once. The Phase 1 test must confirm this with a figure with an arrow.

Modular grid: 4 m wide, 4 m high, half pieces 2 m, snapping 0.5 m.

## 5. Skeletons

| Rig | Used by | Bones max |
|---|---|---|
| `HUM` | Kael, Vespera, Ilse, Ferryman, humans, small enemies | 90 |
| `HUM_L` | Varkos, Chronex, Orvath, Mortheus, Confessor, Warden, Anvil | 120 |
| `HUM_F` | Lumeria, Aetherion: `HUM` proportions plus veil and halo bones | 120 |
| `BEAST` | Khoum only | 100 |

- Same bone names across all humanoid rigs, compatible with Godot's humanoid profile (`SkeletonProfileHumanoid`) for retargeting.
- Fixed sockets: `weapon_r`, `weapon_l`, `back`, `hip_l`, `chest_fx`, `lock_on`.
- At most 4 bone influences per vertex. No scaling on deformation bones.
- Cloth and hair: spring bones (`SpringBoneSimulator3D`), no cloth simulation.
- Control rig in Blender, only deformation bones are exported.

## 6. Animation

**60 fps**, with keys matching the frame data. Frame 1 of the clip is frame 1 of the action.

### 6.1 Root motion or code

| Case | Method | Reason |
|---|---|---|
| Running, jumping, dashing | Code | Response and tuning |
| Player attacks | **Curve in `ActionData`**, extracted from the animation by a tool | Looks authored, stays tunable, scales toward the target |
| Boss attacks | Same, with limits on tracking | Fairness |
| Sever, cinematics, large boss moves | Real root motion | Contact between two figures |
| Hit reactions | Code with a curve | Depends on force |

Clips for attacks are exported **in place**; the extracted curve is stored separately.

### 6.2 Quality steps

Blocking (key poses, correct timing) → feel test in the game → splines → polish → sound and VFX. **No polishing before the feel test is passed**, because timing changes make it worthless.

### 6.3 Hit reactions

Flinch front/back/left/right (additive), stumble front/back, launch, fall loop, knockdown, get up, tech roll, guard hit, guard break, wall impact: 14 clips per full rig. Small enemies share them through retargeting.

### 6.4 Number of clips

| Group | Clips |
|---|---|
| Kael: locomotion and traversal 40, defence and reactions 24, weapons 98, essences 12, Curse Release 3, Sever for regular enemies 6, interaction 7 | **190** |
| 7 major bosses × about 35 | **245** |
| 5 secondary bosses × about 20 | **100** |
| 8 regular enemies × about 14 | **112** |
| Supporting characters and cinematics | **23** |
| **Total** | **≈ 670** |

This number is the largest risk in the project. See risk R-02 for ways to lower it.

## 7. Materials

A few master shaders: `stone`, `metal`, `cloth`, `skin`, `divine`, `glass`, `vfx`. Variants through parameters and instances. Textures: BC, N (OpenGL, Y+), ORM packed. Density 512 px/m for environments, 1024 px/m for characters. Decals and vertex colours against repetition.

## 8. Environments

Each kit: 25–40 modular pieces, 10–20 props, 3–5 hero pieces, 2 tileable materials plus a trim sheet. **Order:** G0 layout → playtest → G1 → lighting → G2. No kit begins before its level has been played in G0.

Collision: simple shapes or convex pieces made by hand; no rendered mesh as collision except the ground. Camera collision has its own layer, so small props do not make the camera jump.

LODs: automatic on import for environments, checked by hand for characters. Occluders for large walls.

## 9. Lighting

Baked `LightmapGI` for static scenes, one directional light with shadows, at most four local shadow lights. In arenas, figures stand out through a rim light tied to the camera. Fog volumes only where they help readability.

## 10. Audio

Delivery in 48 kHz, 24 bit WAV; effects imported as WAV, music and voice as Ogg Vorbis. At least 4 variants for common hits. Layers: swing, impact, material, tail. Loudness target: about −16 LUFS integrated for the mix, peaks below −1 dBTP. Music in stems with bar-accurate transitions; BPM and bars in the file name.

## 11. Acceptance per asset

1. Name and folder correct; import preset used.
2. Inside the limits of [PERFORMANCE_BUDGET.md](PERFORMANCE_BUDGET.md) §4.
3. Entry in [ASSET_LICENSE_REGISTER.md](ASSET_LICENSE_REGISTER.md).
4. Looked at in the game, in motion, in the target light.
5. Compared with the benchmark and approved by a person.

## 12. Tools to build

| Tool | Phase |
|---|---|
| Blender exporter with checks (names, scale, weights) | 1, extended in 7 |
| Frame data linter | 2 |
| Extraction of motion curves and hit paths | 3 |
| Asset linter with budgets and licences | 6 |
| Automatic turntable renders for comparison | 7 |
