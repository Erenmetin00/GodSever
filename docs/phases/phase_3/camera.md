# Phase 3: camera and targeting

Branch `phase-03/camera`. Covers K-06, K-07, K-09, K-20, K-21 with I-31, and the framed view for Sever. K-08 is untouched.

## What exists

| File in `src/camera/` | Purpose |
|---|---|
| `targeting_service.gd` | New: `aim_direction()` (soft target with memory), `is_handover()`, limits for the next target after a kill |
| `shoulder_framing.gd` | While locked, a turn around Kael that uncovers the target |
| `aerial_framing.gd` | Extra distance in air combat |
| `framed_shot.gd` | Framed view of two actors |
| `lock_framing.gd` | New: timed turn after a kill |
| `spring_value.gd` | Number that glides to its goal, the same at every frame rate |

All values are in `data/camera/camera_config.tres`. Technical constants stay in the scripts (margins of the sweep, rest limits, layer masks, the angles a shot tries).

## Wiring the lead has to add

`MovementRoom._wire()`:

```gdscript
input.aim_direction_provider = func(move_world: Vector3) -> Vector3:
	return targeting.aim_direction(player.global_position, -player.global_basis.z, move_world,
			camera_rig.view_origin(), camera_rig.view_forward())
camera_rig.air_combat_provider = func() -> bool:
	return player.current_state() == Player.STATE_ATTACK and not player.motor.grounded
```

`CombatRoom._add_view()`, after `feedback.bind(...)`, and again whenever the setting changes:

```gdscript
camera_rig.shot.motion = feedback.settings.camera_motion
```

Sever: `camera_rig.shot.start(attacker, victim)` when it begins, `camera_rig.shot.stop()` when it ends or is skipped.

Nothing else needs wiring. Without these lines soft targeting, widening and shot simply do not happen. The shoulder and the rules after a kill work at once.

## Behaviour and decisions

- **Soft target.** Scores of Combat Design 12. A new target must rate 0.2 better than the current one. A stick within 20 degrees of one target, with every other target at least 25 degrees further off, wins at once: with the weights alone, a near enemy in the middle of the screen can beat the one the player points at. With a lock the answer is zero, and the locked target is remembered for afterwards. Call it once per physics tick.
- **Shoulder.** The camera turns around Kael, at most 22 degrees, just enough that both outlines touch; less with distance, nothing from 11 m. Kael stays in the centre and the camera still sits straight behind the pivot in the picture, so the old collision code holds. `view_yaw()` remains the line to the target, so stick movement under a lock is unchanged; `view_forward()` is the real picture. **For I-30:** with a lock the two differ by up to 22 degrees.
- **Side.** A new lock keeps the side where the camera is. It changes only if the player pushes the view more than 10 degrees to the other side, or if the other side has been at least 1 m freer for 30f. In a corridor the turn shrinks, because distance is worth more there.
- **Unlocking** leaves the picture still; the steering takes over the turn within about half a second.
- **Air combat** starts with the first attack in the air and lasts until landing. Plain jumps do not widen, because the owner approved them as they are. Limit 8 m.
- **After a kill** the turn takes 28f by eased time. Switching by hand keeps the quick turn of Phase 2. The 60 degrees are measured from the view direction, seen from Kael. `retarget_on_kill = false` switches it off.
- **Shot.** Takes the side with the shortest turn unless another has more room; with less than 1.8 m there is no shot and the normal camera goes on. Look input is dropped while it runs. Ends by itself if an actor vanishes, on teleport, or after 180f. `motion` between 0 and 1 follows it partly, 0 not at all.

## Measured

Command: `pwsh tools/run_tests.ps1 -Suites lint,unit,tests/integration/camera`. Numbers are printed in `reports/tests_integration_camera.log`.

**Approved feel.** Position, direction, field of view and distance of 480 samples (turning, stairs, plain jumps, ten places with walls) against a recording made with the code of `721357b`: largest difference 0.0000005, which is the rounding of the recording.

**Share of the target hidden by Kael** (bodies as capsules, target straight ahead, open ground; worst of three starting views):

| Distance | 1.2 m | 1.5 m | 2 m | 3 m | 4 m | 6 m | 10 m |
|---|---|---|---|---|---|---|---|
| Phase 2 | 74% | 70% | 65% | 55% | 44% | 23% | 0% |
| Now | 37% | 24% | 9% | 0% | 0% | 0% | 0% |

In a corridor 2 m wide the turn is only 3 degrees, so **K-07 stays as it was there**. Camera distance 3.49 m, before 3.59 m.

**Air combat**, rise in 0.3 s, attack after 0.1 s:

- The shadow ends at 90% of the lower half or higher up to 4 m height, 98% at 4 m with a level view.
- On the way up it is still out of view for 0 to 0.33 s up to 3.2 m, up to 0.30 s at 4 m looking down, 0.58 s at 4 m with a level view.
- Back to 4.2 m within 2 s after landing. Fastest 6.6 m/s; the change of speed per frame halves when the frame rate doubles, so there is no jump.

**After a kill:** 35 degrees take 26 to 27f at 60, 120 and 240 fps, up to 112 degrees/s.

**Walls:** no violation in 14400 frames with a locked target 1.5 m away and 11200 frames with shots (135 of 160 places had room), besides the older course tests.

Screenshots of capsules on a plane (locked before and after, air combat before and after, shot) were looked at and match the numbers. They are not in the repository.

## Not tested

- Nobody has played it. Whether shoulder, widening and shot feel good is the owner's judgement.
- Real bodies and weapons: the cover was measured with capsules, without Greatsword, enemy weapons or health bars.
- Soft targeting in a played string: the player's attacks do not use `aim_direction` on this branch yet. Tested up to the intent.
- The shot in a real Sever. Bosses with larger bodies.
- Cost per frame. New while locked: two to three extra sweeps per rendered frame.
- An enemy that passes behind a thin pillar loses the soft target for that moment.

## Unstable test outside this branch

`tests/acceptance/test_reference_camera.gd :: test_camera_stays_out_of_walls_at_20_points` fails in some runs with the engine warning "Interpolated Camera3D triggered from outside physics process". It tests a reference rig of QA, which uses no camera script of the game. An unchanged copy of `721357b` failed the same way in the first 4 of 4 runs of the acceptance suite; this branch failed in 2 of the first 4. Likely cause, not proven: `ReferenceCameraRig` moves in `_process` while physics interpolation is on for it. The real rig switches it off.
