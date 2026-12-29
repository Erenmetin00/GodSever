# GODSEVER — Asset License Register

**State on 2026-12-29: no asset, font, sound, plugin or model has been added to the project.** The tables below are empty on purpose.

This is a working record, not legal advice.

## 1. Rules

1. **No entry, no import.** The entry is made in the same commit as the file.
2. The licence text and proof of purchase are saved, not just linked. Web pages change.
3. Allowed: own work, commissioned work with written transfer of rights, CC0, CC BY, SIL OFL (fonts), MIT/BSD/Apache-2.0 (code), marketplace licences that permit use in a sold game.
4. **Not allowed:** CC BY-NC, CC BY-ND, "personal use", GPL for art or linked code, unclear origin, extracted game files, fan material.
5. CC BY-SA only after a decision log entry.
6. Reference images stay in `reference\` and never enter the game.
7. Commissioned work needs a written contract **before** it starts: rights, exclusivity, right to edit, credits, source files.
8. AI-generated material: must be declared here if ever used. Stores may require disclosure; check the current rules before release.

## 2. Assets

| ID | Asset | Files | Author / source | Licence | Commercial | Attribution needed | Changed | Proof | Added |
|---|---|---|---|---|---|---|---|---|---|
| — | none | | | | | | | | |

IDs: `A-0001` onward, never reused. A removed asset stays listed with a removal date.

## 3. Software shipped with the game

| ID | Component | Version | Licence | Notice required | State |
|---|---|---|---|---|---|
| S-01 | Godot Engine | 4.7.2 | MIT | Yes, plus the engine's third-party notices | planned |

The credits screen must include Godot's licence text and third-party notices; the engine provides them through `Engine.get_license_text()` and `Engine.get_copyright_info()`.

## 4. Development tools (not shipped)

| Tool | Version | Licence | Note |
|---|---|---|---|
| GUT | 9.7.1 | to be verified at installation | planned; exclude from exports |
| Blender | 5.3.0 | GPL | Does not affect files made with it |
| Audacity | 3.7.7 | to be verified | Does not affect files made with it |

## 5. Commissions

| ID | Person | Work | Contract date | Rights | State |
|---|---|---|---|---|---|
| — | none | | | | |

## 6. Check before release

- [ ] Every file in `assets/` and `addons/` has an entry (automated from Phase 6).
- [ ] Every proof can be opened.
- [ ] Every required attribution appears in the credits.
- [ ] Title and names have been checked for trademarks.
- [ ] Store disclosure on AI use is correct.
