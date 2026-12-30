# GODSEVER — Performance Budget

Status: Phase 0 draft for review. These are limits to design against. **Only the empty arena, the grey test room, software latency and fights of 8 placeholder enemies have been measured** ([Phase 1](../PHASE_1_REPORT.md), [Phase 2](../PHASE_2_REPORT.md), [Phase 3](../PHASE_3_REPORT.md)); click-to-photon latency has not. Phase 6 replaces estimates with data.

## 1. Target

| | |
|---|---|
| Reference machine | Ryzen 5 5500, RX 6700 XT 12 GB, 16 GB RAM, Windows 11 |
| Setting | 1920×1080, native resolution, preset High |
| Frame rate | 60 FPS: 99% of frames ≤ 16.7 ms, 99.9% ≤ 20 ms |
| Hitches | none over 33 ms during combat |
| Working budget | **14.0 ms**, leaving 2.7 ms reserve |

The development machine *is* the reference machine but has a 1440p 240 Hz display. Every measurement must state resolution, renderer, V-Sync and build type. Only exported release builds count for acceptance.

A lower minimum specification is desirable commercially but undefined, because no such machine is available (open decision O-06). VRAM is kept at 6 GB to leave that door open.

## 2. CPU (main thread, worst combat case)

| Area | ms |
|---|---|
| Gameplay scripts: player, 8 enemies or boss, resolver | 3.0 |
| Physics and shape queries | 1.5 |
| Animation: 9 skeletons, IK | 2.0 |
| AI and navigation | 1.0 |
| VFX, audio, UI | 1.5 |
| Render preparation | 3.0 |
| Reserve | 2.0 |
| **Total** | **14.0** |

One tick of gameplay, physics and AI may take at most 5.5 ms. If two ticks fall into one frame, the frame takes about 17.5 ms without the reserve, which only the 99.9% limit allows, so this must stay rare.

**Consequence for 120 Hz:** two ticks per frame would then be normal, so one tick could take at most **2.75 ms**, half as much. 120 Hz is therefore not a free fallback for latency. Phase 1 can only show that it feels better; whether it is affordable is confirmed in Phase 2 with real combat.

## 3. GPU at 1080p

| Pass | ms |
|---|---|
| Depth and opaque geometry | 4.0 |
| Shadows | 2.5 |
| Lighting, ambient occlusion | 2.0 |
| Volumetric fog | 1.0 |
| Transparency and particles | 2.0 |
| Post-processing, anti-aliasing, UI | 1.5 |
| Reserve | 1.0 |
| **Total** | **14.0** |

## 4. Content limits

| Item | Limit |
|---|---|
| Draw calls per frame | 2,500 |
| Triangles per frame, including shadows | 4 million |
| Kael, LOD0 including weapon | 60k triangles, 5 materials, 90 bones |
| Major boss, LOD0 | 80k, 6 materials, 120 bones |
| Secondary boss, LOD0 | 60k, 5 materials, 100 bones |
| Regular enemy, LOD0 | 25k, 2 materials, 60 bones |
| Modular piece | 0.5–8k |
| Hero textures | 2K per set, 4K only for Kael and major bosses |
| Shadow-casting lights | 1 directional plus 4 local |
| Particle count, worst case | 20,000 GPU |
| Fullscreen transparent layers | at most 3 |
| Active regular enemies | 8 |

LOD guide: LOD1 50%, LOD2 25%, LOD3 10% of LOD0. Godot can generate mesh LODs on import; characters are checked by eye.

## 5. VFX cost classes

| Class | GPU limit | Example | Simultaneous |
|---|---|---|---|
| S | 0.1 ms | hit spark | 12 |
| M | 0.4 ms | launcher, parry | 4 |
| L | 1.0 ms | essence cast | 2 |
| XL | 2.0 ms | boss event | 1 |

All classes at maximum would exceed the 2 ms transparency budget. A VFX manager therefore scores running effects and lowers quality or skips the least important ones. Telegraphs are never skipped.

## 6. Memory and loading

| Item | Limit |
|---|---|
| VRAM | 6 GB |
| System memory | 5 GB |
| Install size | 20 GB |
| Mission load from SSD | 10 s |
| Boss retry until control | 5 s |
| Save | 50 ms, no visible hitch |

Do not design around automatic texture streaming. Its state in 4.7 was not verified; memory is planned as if everything in a mission stays loaded. Missions are split into 2–4 zones loaded in the background.

## 7. Latency

From input event to the first simulation tick that reacts: **at most 1 tick** (16.7 ms). From click to visible change, measured by high-speed camera at 60 FPS: **target 85 ms or less**, measured for the first time in Phase 1. If missed, options in order: reduced frame queue, less interpolation on Kael, 120 Hz simulation (only if §2 allows it).

## 8. Quality presets

| | Low | Medium | High (target) | Ultra |
|---|---|---|---|---|
| Resolution scale | 67% FSR 2 | 77% FSR 2 | 100% | 100% |
| Shadows | 1024 | 2048 | 4096 | 4096, more lights |
| Ambient occlusion | off | half | half | full |
| Volumetric fog | off | low | medium | high |
| Particles | 40% | 70% | 100% | 100% |
| Anti-aliasing | FSR 2 | FSR 2 | SMAA | MSAA 2× |

Temporal methods smear fast weapons, so High uses SMAA. Global illumination is baked (`LightmapGI`); real-time GI is not in the budget.

## 9. Measuring

| Scene | Contents |
|---|---|
| `perf_empty` | Empty arena: baseline |
| `perf_crowd` | 8 enemies fighting, Kael with scripted inputs |
| `perf_boss` | Worst boss phase from a recording |
| `perf_vfx` | Resonances and maximum VFX |
| `perf_level_*` | Camera flight through each mission |

Runs last 60 s after a 10 s warm-up and record frame times, draw calls, VRAM and pipeline compilations from the engine's performance monitors. Results are stored with commit hash. More than 5% regression in the 99th percentile requires an explanation before merging. Thermal state and background programs vary, so a suspicious result is repeated three times and the median is used.

## 10. If over budget

1. Shadow count and resolution. 2. Transparent area. 3. Volumetric fog. 4. Material and draw call count. 5. Move a proven script hotspot to GDExtension. 6. Fewer enemies. Animation quality on Kael and telegraphs are cut last.
