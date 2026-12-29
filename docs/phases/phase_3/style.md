# Phase 3: Defiance, feedback, readability, saving

Branch `phase-03/style`. Covers Defiance (I-32, I-33, K-23), its display, the playtest log, feedback for the new events, K-17 and simple saving.

## What exists

| Place | Purpose |
|---|---|
| `src/combat/style/defiance*.gd`, `data/combat/style/defiance_config.tres` | Ranks, points, freshness, decay. Deterministic, never touches damage |
| `src/combat/style/combo_book.gd`, `playtest_log.gd` | List of different combos for playtests |
| `src/ui/`, `scenes/ui/defiance_hud.tscn`, `data/combat/style/defiance_texts.csv` | Rank name, engraved line, five bonds that are cut one by one. English only |
| `src/feedback/player_cues.gd`, `feedback_director.gd` | Charge levels, plunge landing, Sever, absorbed hit, shield, shield break, rank up |
| `src/core/save/` | Three slots plus settings |
| `src/vfx/color_vision.gd`, `scenes/vfx/vision_check.tscn` | Colour blindness simulated on rendered telegraphs |
| `scenes/vfx/feel_demo.tscn` | Pictures of every effect, at 60 and 120 Hz |

All looks and sounds are placeholders of level G1 or below.

## Wiring the lead has to add

`project.godot`; without it the display shows the keys. The file is made by the first import:

```ini
[internationalization]
locale/translations=PackedStringArray("res://data/combat/style/defiance_texts.en.translation")
```

Room, after the player and `feedback` are bound:

```gdscript
defiance = Defiance.new(preload("res://data/combat/style/defiance_config.tres"))
defiance.bind(director.context, player)
player.revived.connect(defiance.reset)
feedback.bind_defiance(defiance)
var hud: DefianceHud = preload("res://scenes/ui/defiance_hud.tscn").instantiate()
add_child(hud)
hud.bind(defiance)
if PlaytestLog.is_wanted():
	playtest_log = PlaytestLog.new()
	playtest_log.bind(director.context, player, defiance)
```

```gdscript
func _physics_process(_delta: float) -> void:
	var frames: float = CombatClock.frames_per_tick()
	defiance.tick(frames)
	if playtest_log != null:
		playtest_log.tick(frames)

func _exit_tree() -> void:
	if playtest_log != null:
		playtest_log.finish()
```

Saving (slots 0 to 2):

```gdscript
var saves := SaveSlots.new()
var settings: SettingsData = saves.load_settings()
settings.apply_to(feedback.settings)
director.context.hitstop_scale = settings.hitstop
var progress: ProgressData = saves.load_progress(slot)
progress.complete_encounter(id)
progress.note_rank(defiance.best_rank, defiance.config)
saves.save_progress(slot, progress)  # returns an Error; show it
```

`settings.lock_after_kill` and `settings.game_speed` have to be handed on by the lead. Nothing in this branch reads them.

## Contracts with other branches

- **Sever hitstop**: the player's code adds the 14 frames, because feedback must not write to the simulation. `phase-03/player` does this. Feedback strikes on `context.severed`.
- **Shield break**: recognised by `GUARD_BROKEN` or reaction `GUARD_BREAK` together with `guard_damage > 0`, set before `hit_resolved`. `phase-03/enemies` does this in `on_hit_received`.
- The framed shot of Sever belongs to the camera. Feedback adds an 8 % zoom; both together have not been seen.

## Decisions (for the decision log)

- **K-23**: a perfect dodge or parry pays once per enemy attack, not per negated hit. Otherwise an attack with many hits would be worth more than a hard one. The next attack of that enemy pays again.
- Added to the design: a rank just reached does not decay for 120 frames (0 = literal design), points stop at 1500, an enemy counts as attackable up to 25 m.
- Hits on a shield count as connecting. An absorbed hit neither pays nor costs. A guard break costs a rank. Decay runs in real frames, also in hitstop.
- **Different combo**: at least 3 different successful actions in a row. The row ends on a miss, after 45 frames without an attack, or when an action repeats. Two rows are the same if one is the beginning of the other.
- Playtest log: `user://playtest/combos_<time>.json`, only in debug builds with a window or with `--playtest-log`. No network, no personal data.
- **Telegraphs**: opaque dark rim, 7 % larger quad, and tone mapping is undone in the shader. ACES had turned the amber of Crushing (`ffa31a`) into yellow (`ffd148`) on the screen. The correction assumes ACES with white 1 and exposure 1, as in the present rooms; after a change of the environment run `vision_check` again.
- **Perfect dodge**: a bow around Kael runs out during the 24 frames in which the attacker is slow. It is open, the ring of a Clash is closed.
- Saving: JSON with checksum, written to a temporary file, checked, then moved; the last good save stays as backup. A damaged file never replaces the backup, a newer version is never overwritten. No real migration exists yet; the chain is tested with two made-up steps.

## Measured

`pwsh tools/run_tests.ps1`, last full run: **not green**, 1 failed test. Lint 0 errors, unit 265/265, integration 408/408, combat acceptance 86/86, scenarios 32/32, 100 identical runs, acceptance **84/85**.

The failure is `test_reference_camera.gd :: test_camera_stays_out_of_walls_at_20_points`, an engine warning "Interpolated Camera3D triggered from outside physics process". It comes and goes: 6 of 8 runs of this branch failed, and 1 of 8 runs of the untouched base `721357b`, that one while other tests ran beside it. This branch changes no camera, room or acceptance file. The higher rate here is not explained; failed runs were the slower ones (22.8 s and more, passed ones 22.0 s and less).

Contrast at the edge of the telegraphs (`scenes/vfx/vision_check.tscn`, Machado 2009, full severity), lowest of six backgrounds:

| Vision | Crushing | Unparryable | Clash |
|---|---|---|---|
| Normal | 10.0 | 5.0 | 4.0 |
| Protan | 8.6 | 3.4 | 4.0 |
| Deutan | 10.9 | 6.0 | 4.0 |
| Tritan | 9.0 | 4.6 | 4.0 |

Before, the lowest values were 1.2, 1.1 and 1.5 for normal vision; those were taken without tone mapping. Smallest colour difference between two classes (CIELAB): 26, Crushing and Unparryable for deutan. At most 34 % of the lit pixels are shared by two symbols, so shape carries the meaning as well.

60 against 120 Hz (`feel_demo.tscn`, `--fixed-fps 120 -- --hz=120`): 18 effects, 6 moments each, mean difference at most 3.0 of 255. Sparks are random and differ in every run.

Sounds: `python tools/audio/check_sounds.py`, 82 files, 0 problems.

With the branch `phase-03/player` (which contains enemies and camera) in a throwaway copy: no merge conflicts; lint without errors, unit 317, player combat 127 including three temporary checks of plunge, charge and Sever with the real player at 60 and 120 Hz, style 28, feedback 71, interface 7, enemies 72, all passed. The temporary checks are not in the repository.

## Not tested

- **Nobody has judged the sounds by ear.**
- No colour-blind person has seen the telegraphs. K-17 stays unverified until then. The simulation used flat backgrounds, not a fight.
- Whether the perfect dodge, the rank display and the new effects are clear in play. Only still pictures were looked at.
- Rumble on a real gamepad (K-15, K-16).
- The display was looked at in 1920x1080 at 60 Hz only. On bright backgrounds just the outline carries the text.
- A real shield break from the Shieldbearer through to picture and sound; both sides are tested separately.
- A real full disk or power loss; both are simulated.
- `feel_demo` reports 1 to 4 resources still in use at exit. Cause not examined.
