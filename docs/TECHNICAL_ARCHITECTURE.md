# GODSEVER — Technical Architecture

Status: matches the code of Phase 2, waiting for the owner's approval. **Canonical for** engine choices, folder structure, naming, contracts and schemas. Parts marked *planned* have no code yet.

## 1. Environment (inspected 2026-12-29)

| Item | Found | Consequence |
|---|---|---|
| Godot 4.7.2 stable, standard build | `D:\Tools\Godot\4.7.2\` (self-contained: `_sc_` file, own templates) | Pinned version |
| Godot console executable | **Fails with "error 193" when its path contains a space** | Keep it in the folder above |
| Export templates | 4.7.2 Windows templates, checksum verified | Ready |
| Blender 5.3.0 | Registered under `C:\Program Files`, but that folder is gone. It runs from `D:\C Diskinden Tasinanlar\Masaustu\ECHOLALIA\Blender Foundation\Blender 5.3\` | `.glb` route tested in Phase 1. **Do not delete that folder**, or reinstall Blender first |
| Git 2.56.1, Git LFS 3.8.1 | installed, local repository since Phase 1 | No remote yet (O-04) |
| Python 3.14.7, Node, VS Code, Audacity 3.7.7 | installed | Tool scripts in Python |
| .NET SDK, SCons, ffmpeg, GitHub CLI | not found on PATH | No C#; no native extensions for now |
| Hardware | Ryzen 5 5500, RX 6700 XT, 16 GB, 2560×1440 at 240 Hz | Is the target machine. Measurements must force 1080p |
| Disk | C: 26 GB free, D: 577 GB free | Art sources and builds belong on D: |

## 2. Engine decisions

| Topic | Decision | Reason |
|---|---|---|
| Language | Statically typed GDScript | .NET absent; fastest iteration. GDExtension only for a hotspot proven by a profile |
| Physics | Jolt, selected explicitly | Default for new projects since 4.6; do not rely on "DEFAULT" |
| Renderer | Forward+, D3D12 on Windows, Vulkan as fallback | 4.6+ default for new projects; compared in Phase 1, D3D12 kept (D-30) |
| Simulation | 60 Hz physics tick, physics interpolation on | Frame data maps 1:1 to ticks |
| Shader stutter | Ubershaders, precompilation, shader baker in export | Built into the engine. **A headless export skips the baker silently**; use `tools/export_release.ps1`, which checks the result |
| Tests | GUT 9.7.1 | Release listed for Godot 4.7.x |

**Tick rate risk.** At 60 Hz with interpolation the picture can trail the simulation by up to one tick (16.7 ms), and the development monitor runs at 240 Hz. Phase 1 compared both and stayed at 60 Hz (D-31). Data stays in 60ths of a second either way, through `CombatClock.frames_per_tick()` (1 or 0.5). 120 Hz halves the CPU time available per tick, see Performance Budget §2.

**Upgrade policy.** Patch releases after a green test run. Minor releases only between phases and never after Phase 9. Every upgrade is a decision log entry.

## 3. Principles

1. **Logic decides, animation shows.** State machines and frame data own gameplay. AnimationTree never decides what is allowed, and method tracks never deal damage.
2. **Data in Resources, behaviour in small scripts.** New content should be mostly new `.tres` files.
3. **Composition.** Actors are nodes with components. Inheritance at most two levels deep.
4. **Calls down, signals up.** Parents call children, children emit signals. Siblings do not know each other.
5. **One simulation path.** All gameplay in `_physics_process`; `_process` only for camera, UI and visuals.
6. **Size limits.** Script: warning at 300 lines, needs justification at 500. Function: 40 lines.

## 4. Folder structure

```
GodSever/
├─ project.godot
├─ AGENTS.md  README.md  PHASE_*_REPORT.md
├─ docs/
├─ addons/                 # third-party only, version recorded in the licence register
├─ src/
│  ├─ core/                # clock, input actions; planned: pools, save, scenes, settings
│  ├─ combat/              # actions, hits, defence, lint; planned: style
│  ├─ actors/
│  │  ├─ player/           # controller, input, states
│  │  ├─ enemies/          # shared AI, archetypes
│  │  └─ bosses/           # planned: framework, one subfolder per boss
│  ├─ divinity/            # planned: essences, resonances
│  ├─ weapons/             # weapon visuals, trails, path authoring; planned: mechanics
│  ├─ feedback/            # turns fight events into sound, sparks, camera, rumble
│  ├─ camera/  world/  narrative/  audio/  vfx/  ui/
│  └─ debug/               # excluded from release exports
├─ data/                   # .tres, mirrors src/
├─ assets/                 # imported runtime files only
│  ├─ characters/  weapons/  environments/  vfx/  audio/  ui/
├─ scenes/                 # composed scenes: levels, hub, test rooms
├─ tests/
│  ├─ unit/  integration/  acceptance/  scenarios/  performance/
└─ tools/                  # Python and editor scripts
```

Sources such as `.blend`, `.wav` projects and layered textures live **outside** the Godot project in `GodSever-Source` on D:, see [ASSET_PIPELINE.md](ASSET_PIPELINE.md).

## 5. Naming

| Item | Rule | Example |
|---|---|---|
| Files, folders | `snake_case` | `hit_resolver.gd` |
| Classes, nodes | `PascalCase` | `HitResolver` |
| Signals | past tense | `hit_landed` |
| Private members | leading underscore | `_buffer` |
| Resources | `type_name.tres` | `attack_gs_l1.tres` |
| Data IDs | `StringName`, stable forever | `&"gs_l1"` |
| Units in names | when unclear | `duration_frames`, `radius_m` |
| Art assets | see Asset Pipeline §3 | `SM_`, `SK_`, `T_` |

**Upper and lower case in tools:** always use locale-independent functions (`ToLowerInvariant()` in PowerShell). The development system is Turkish, where `I` becomes `ı`; this already produced a wrong file name during Phase 0.

IDs are lowercase with underscores; the documents print them in capitals with hyphens (`GS-L1` is `gs_l1`).

## 6. Runtime structure

### 6.1 Autoloads (complete list, all planned)

Up to Phase 3 no autoload exists and none was needed.

`Settings`, `SaveService`, `SceneRouter`, `AudioService`, `PoolService`, `GameState`, `DebugService` (stub in release). A new autoload needs a decision log entry. There is **no global event bus**: a `CombatContext` object is created per arena and handed to actors.

### 6.2 Actor composition

```
Player (CharacterBody3D)
├─ CombatClock          local time: hitstop, slow
├─ InputBuffer          player only
├─ ActionRunner         runs one ActionData, reports phase and cancel permissions
├─ StateMachine         locomotion, airborne, action, reaction, sever, dead
├─ Motor                the only component that changes velocity
├─ HitScanner           shape queries along the weapon path
├─ Hurtboxes (Area3D)
├─ DefenseComponent     i-frames, parry, guard, armour
├─ HealthComponent  PoiseComponent  GuardValueComponent (shielded enemies)   planned: StatusComponent
├─ LoadoutComponent     planned: weapons, essences (player and Aetherion)
└─ Visual               placeholder bodies, trails; planned: skeleton, AnimationTree; may be removed without breaking logic
```

Enemies replace `InputBuffer` with an `EnemyBrain`. Both feed the same `ActionRunner`. The last line is a testable requirement: **combat must run headless without `Visual`.**

### 6.3 Order within a tick

1. Clocks compute each actor's local delta.
2. Intent: read input buffer, run AI.
3. `StateMachine` and `ActionRunner` advance; requests are accepted or refused.
4. `Motor` moves the actor.
5. `HitScanner` collects contacts for all actors.
6. `HitResolver` resolves **all** contacts together, so node order never decides who wins.
7. Reactions, stagger, resources, style. Hitstop starts with the next tick.
8. `FeedbackDirector` listens to `CombatContext`: sound and sparks at once, camera and rumble with the next rendered frame. It never writes to the simulation.

A `CombatDirector` in each arena drives the sequence explicitly instead of trusting the scene tree order.

**Freed actors.** An enemy that leaves is removed from the director and every owner forgets it in the same call (`CombatRoom.clear_enemies()`). A call on a freed object is only an error message in debug builds, but corrupts memory in the long run and crashed the release benchmark in 7 of 15 runs (K-28).

### 6.4 Time

`CombatClock.scale` combines hitstop (0), status (e.g. 0.4) and debug speed. Rule: hitstop wins; among slows, the strongest applies. AnimationTree uses `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` and is advanced with the local delta, so logic and pose cannot drift. `Engine.time_scale` is reserved for the accessibility speed option and set only by `GameSpeed`. It changes the engine's delta but not the number of ticks, so `CombatClock.frames_per_tick()` applies it; nothing else may read it. Slow motion for debugging skips ticks instead.

### 6.5 Hit detection

- Hurtboxes are `Area3D` on their own collision layer. **Hitboxes are not nodes.** During active frames `HitScanner` runs `PhysicsDirectSpaceState3D.intersect_shape` along the path between the previous and current weapon pose, in substeps no longer than half the shape's thickness. This avoids tunnelling and the delay of overlap signals.
- Weapon paths will be **baked** from the animation (planned, Phase 3) into `HitPathData` by an editor tool. Hits therefore do not depend on blending and work headless. Before animations exist, simple hand-authored arcs use the same format.
- Each action has a hit registry: a target is hit once per hit group.

### 6.6 Hit resolution

```
HitRequest ─► valid? ─► i-frames? ─► parry? ─► guard? ─► armour? ─► damage ─► HitResult
               │          │           │         │
               └ ignored  └ perfect   └ perfect └ guarded / broken
                            dodge       parry
```

`HitResolver` is a pure function of its inputs: no nodes, no randomness, no side effects. It is the most heavily tested class in the project.

### 6.7 Animation

- AnimationTree: a small state machine for locomotion, OneShot layers for actions, additive layers for hit reactions. `ActionRunner` names the clip; transitions are set by the action, not by conditions in the tree.
- Clips are played so that the authored frame data match. If a clip's length differs, the import check fails; the engine never stretches silently. Riposte skips the first half of the startup instead of speeding it up.
- Movement in attacks comes from `motion_keys` in the action data. Details in Asset Pipeline §6.
- IK (engine modifiers such as `TwoBoneIK3D` and `LookAtModifier3D`) only for feet, gaze and hands, never for hit detection.

### 6.8 Camera

`CameraRig` runs in `_process` with its own interpolation switched off, following `get_global_transform_interpolated()`. Collision uses a shape cast, contracts quickly and returns slowly. Teleports call `reset_physics_interpolation()` after the move. Targeting is a separate `TargetingService` that knows nothing about the camera node.

## 7. Resource schemas

```gdscript
class_name ActionData extends Resource
@export var id: StringName
@export var priority: int = 20             # Combat Design §5.2
@export var startup_frames: int
@export var active_frames: int
@export var recovery_frames: int
@export var cancel_frame: int = FINISHER   # -1
@export var commitment: Commitment         # FREE, FIRM, COMMIT
@export var animation: StringName          # used from Phase 3 on
@export var turn_limit_deg: float = 60.0
@export var motion_keys: PackedVector2Array  # frame, metres forward (D-35)
@export var hits: Array[HitData]
@export var path: HitPathData              # one path for hit, visual and trail (D-36)
@export var followups: Dictionary[StringName, StringName]   # input action -> action id
@export var requires: Array[StringName]    # mastery, status; not read yet
@export var is_air: bool
@export var air_hold_frames: int
@export var armour: HitData.Reaction       # reactions up to this strength are ignored ...
@export var armour_first_frame: int        # ... during these frames
@export var armour_last_frame: int
@export var pause_first_frame: int         # late press of the string -> pause_followup (I-21)
@export var pause_last_frame: int
@export var pause_followup: StringName
@export var charge_levels: PackedVector2Array  # frame, power multiplier (I-20)
@export var charge_skip_frames: int        # part of the startup the hold has already played
@export var is_plunge: bool                # waits for the ground before its last hit group (I-22)
@export var absorb_first_frame: int        # swallows one hit (I-24)
@export var absorb_last_frame: int
@export var absorb_damage_share: float

class_name HitData extends Resource
@export var group: int                     # one hit per target per group
@export var first_frame: int
@export var last_frame: int
@export var power: float
@export var stagger: float
@export var attack_class: AttackClass      # NORMAL, CRUSHING, UNPARRYABLE, CLASH
@export var flags: int                     # LAUNCH, GUARD_CRUSH, DERIVED, SLAM; PULL is planned
@export var reaction: Reaction             # strongest reaction this hit can cause
@export var hitstop_frames: int
@export var knockback_m: float
@export var launch_height_m: float
@export var juggle_weight: float           # Combat Design §6
@export var feedback: ImpactFeedbackData

class_name HitPathData extends Resource    # capsule in the actor's space, -Z forward
@export var frames: PackedFloat32Array     # rising, first key is 0
@export var grips: PackedVector3Array
@export var directions: PackedVector3Array # unit vectors, grip to tip
@export var length_m: float
@export var radius_m: float
@export var handle_m: float                # part next to the grip that does not hurt

class_name WeaponData extends Resource
@export var id: StringName
@export var actions: Dictionary[StringName, ActionData]     # slot -> action
@export var visual_scene: PackedScene
@export var mechanic_script: GDScript      # planned: WeaponMechanic

# Planned, no code yet:

class_name EssenceData extends Resource
@export var id: StringName
@export var ichor_cost: int
@export var cooldown_seconds: float
@export var cast_action: ActionData
@export var cast_script: GDScript          # EssenceCast
@export var infusion: ModifierData
@export var trait_modifier: ModifierData
@export var state: StatusData
@export var devour: ModifierData
@export var temper: ModifierData

class_name ResonanceData extends Resource
@export var first: StringName
@export var second: StringName             # alphabetical, order-independent
@export_enum("EXTEND", "BURST", "MOVE", "REFUND", "ADD_STAGGER", "COPY") var operation: int
@export var parameters: Dictionary[StringName, float]
@export var lockout_seconds: float = 6.0

class_name BossPhaseData extends Resource
@export var health_from: float             # 1.0 .. 0.0
@export var attacks: Array[BossAttackData]
@export var transition: ActionData
@export var arena_event: StringName

class_name BossAttackData extends Resource
@export var action: ActionData
@export var telegraph_frames: int
@export var min_range_m: float
@export var max_range_m: float
@export var base_weight: float
@export var cooldown_seconds: float
@export var tracking_stop_frames: int = 8
```

`ActionData` for enemies uses `startup_frames` equal to `telegraph_frames`; the linter checks it.

Resources are **read-only at runtime**. Changing state lives in components, since loaded resources are shared.

## 8. Contracts

GDScript has no interfaces; contracts are `@abstract` base classes kept as small as possible. The three below are planned.

```gdscript
@abstract class_name EssenceCast extends RefCounted
@abstract func can_cast(context: CombatContext, caster: CombatActor) -> bool
@abstract func begin(context: CombatContext, caster: CombatActor, data: EssenceData) -> void
@abstract func tick(frames: float) -> bool          # false = finished
@abstract func cancel() -> void                     # must leave nothing behind

@abstract class_name WeaponMechanic extends RefCounted
@abstract func on_action_started(action: ActionData) -> void
@abstract func on_hit(result: HitResult) -> void
@abstract func modify_request(request: HitRequest) -> void
@abstract func reset() -> void

@abstract class_name BossMechanic extends Node
@abstract func enter_phase(index: int) -> void
@abstract func tick(frames: float) -> void
@abstract func score_modifier(attack: BossAttackData) -> float
@abstract func cleanup() -> void
```

| Contract | Guarantees |
|---|---|
| `ActionRunner` | Owns the cancel rules; nobody repeats them. Emits `action_started`, `phase_changed`, `action_finished(action, reason)` |
| `HitResolver.resolve(request, defence, config) -> HitResult` | Pure and deterministic |
| `Motor` | The only writer of `velocity`; others submit requests |
| Planned: `StatusComponent.apply(status, source)` | One instance per state; refuses `DERIVED` sources |
| Planned: `PoolService.acquire(scene)` / `release(node)` | `reset_for_pool()` is called on every release |

## 9. AI

- **Regular enemies:** a small state machine (approach, circle, attack, retreat, reaction) plus utility choice of attack. `AttackTokens` in the `CombatContext` limits simultaneous attackers and keeps the line of who is next. `EnemySenses` holds everything an enemy may know, including whether it is on the screen.
- **Encounters:** an encounter brings in its enemies from bodies prepared before the fight, because creating one during a fight costs milliseconds (K-26).
- **Bosses:** `PhaseController` → `AttackSelector` → `ActionRunner`, plus `BossMechanic`.
- **Seeded randomness** per fight, stored in recordings, so a fight can be repeated.
- Navigation: `NavigationAgent3D` for regular enemies, direct steering inside boss arenas. Path updates at most every 12 ticks per enemy, staggered.

## 10. Services (planned, except saving)

**Save.** Built in Phase 3 as plain objects (`SaveSlots`, `SaveStore`), owned by the played room through `FightSession`; tests and benchmarks write nothing. JSON in `user://saves/`, with `schema_version` and checksum. Write to a temporary file, check, rotate the old one into a backup, then rename. Loading tries the save, then the backup. Migrations are functions from version N to N+1, each with a stored test file. **Not** `.tres`: resource files can carry scripts and are unsafe as user data. Three slots, plus separate settings.

**Scenes.** `SceneRouter` loads in threads, shows a loading screen, instantiates, warms up pools and pipelines, fades in. One persistent `Main` scene; levels are its children.

**Audio.** Buses: Master, Music, SFX, Voice, UI, plus a Telegraph bus that ducks SFX. Interactive music with the engine's interactive and synchronised streams. Limited number of voices per sound event.

**VFX.** Effects are pooled scenes with a `VfxHandle`, quality levels and a cost class (see Performance Budget §5).

**Pooling.** Only for frequently used items: hit effects, projectiles, damage echoes, regular enemies per encounter. Not for everything.

**Settings.** Quality presets, resolution scale including FSR, frame limit, V-Sync, accessibility. Saved separately and applied before the first scene.

**Localisation.** `tr()` with keys and CSV from the first text.

## 11. Debugging tools

Debug builds have an overlay with values of the fight and the current action (F3), hit shapes (F4), pause, single tick and slow motion (F5 to F7). Fights can be replayed with a seed in tests (`tests/scenarios`). Planned: spawn menu, boss phase jump, on-screen budgets.

## 12. Automated testing

Unit tests for pure logic, integration tests for scenes, recorded scenarios for combat, and linters for data. See [QA_TEST_STRATEGY.md](QA_TEST_STRATEGY.md).

**Determinism is only claimed on the same machine and build.** Jolt and floating point are not relied on across machines.

## 13. Version control

- One Git repository for the game, `.gitattributes` with LFS for binary formats, `.godot/` ignored. A separate store for art sources.
- `main` is always playable. Short branches `feature/`, `fix/`, `content/`, `docs/`; merge after tests pass.
- Commit messages: `area: what changed`, e.g. `combat: extend parry window to 6f`. Tuning changes name the reason.
- Tags at each phase: `phase-01`, `slice-gate`. Scenes (`.tscn`) and resources (`.tres`) stay in text form; only one person edits a scene at a time.
- LFS storage on a hosted service has limits and costs; choose the host before the first art commit (open decision O-04).

## 14. Rejected options

| Option | Reason |
|---|---|
| Gameplay inside AnimationTree | Not testable, hard to compare in version control |
| `Area3D` signals for hits | Late, dependent on tick order, tunnelling |
| Global hitstop with `Engine.time_scale` | Freezes camera, UI and other enemies |
| Entity component framework | Solves a problem that 8 enemies do not have |
| Behaviour tree plugin | A dependency for something small; reconsider in Phase 5 |
| Third-party controller or camera plugins | This is the core of the game |
| Deterministic lockstep simulation | No multiplayer |
