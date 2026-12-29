# Review: GODSEVER Blender Tools v0.2.0

**Recommendation: adopt parts, as ideas and not as code. Do not adopt the add-on.** Nothing was integrated.

Tried on 2026-12-29 outside the project on copies, with Blender 5.3.0 (`--background --factory-startup`, own
`BLENDER_USER_RESOURCES`) and Godot 4.7.2. The add-on was not installed.

## Safety

All Python files were scanned and most were read. No network access, `eval`, `exec` or shell command; `subprocess` and
add-on installation only in its tests. Files are written only for reports, curves, manifests and exports. Its manifest
says GPL-3.0-or-later: copying code into the project needs a decision first.

## Its own tests

| Test | Result here | Its report |
|---|---|---|
| Unit tests, Python 3.13 and 3.14 | 207 of 210 | all pass |
| Integration tests inside Blender | 58 of 58 | pass, never run in the Blender program |
| CLI tests that start a process (3), installation tests | not run | |

The 3 failures are in `test_material_rules.py`: on Windows `os.path.basename("//tex/x.png")` is empty, so a texture lying
directly in a folder next to the .blend is reported with a wrong name.

## On Kael

| Command | Result |
|---|---|
| `budget`, `sockets` | correct: 2017 triangles, 5 materials, 29 bones, sockets accepted |
| `validate` | 73 errors. 40: clips must start at frame 1, ours start at 0 (phase plan). 28: "travels" although only the weight shifts. One right: the mesh has no UV map |
| `motion`, Root travels | exact: at most 0.0 cm from `motion_keys` in all 16 actions |
| `motion`, clip in place | **harmful:** takes the hips' weight shift for travel (0.75 to 0.94 m in L1 to L4) and removes it. Reports no error |
| `export` | writes the file and returns exit code 1 because of the errors above; `--strict` writes nothing. Warns about output on C:, where this project lies |
| `lod` | 1007 triangles for LOD1; not judged by eye |
| `library` | expects `getup` and `techroll`; ours are `get_up` and `tech_roll` |

It has no check for length = Total and none for the weapon against `HitPathData`, the two checks this phase depends on.
Its motion files use seconds and +Z; `ActionData` uses frames and forward metres.

## Claims it marks as untested in Godot 4.7.2

| Claim | Result |
|---|---|
| Import, clip times, 60 FPS setting | correct: `kael_gs_l1` has 38 frames |
| `_loop` makes a clip loop | correct, but the import also removes the suffix from the name; not documented |
| Sockets with `BoneAttachment3D` | correct: 0.0 m apart in 3 frames for all 6 |
| Figure faces +Z | correct |
| Import with a humanoid `BoneMap` | works with a map made by script; automatic filling in the editor not tested |
| Reader for `.motion.json` | works, 0.27 mm off at most |
| glTF extras arrive as metadata `extras`; LOD import script | correct: ranges 0 to 15 m and from 15 m on are set |

## Worth taking over, written anew

1. Checks on import: budget, UV map, facing, height, applied scale, names, clips that loop by accident.
2. LOD distances through glTF extras and an import script, once LODs are needed.

What the project already has covers the rest: `extract_clip_data.gd` writes our formats and compares with the data.

## Not tested

User interface, installation, retargeting, material tools with real textures, FBX, Mixamo files, batch import of many files.
