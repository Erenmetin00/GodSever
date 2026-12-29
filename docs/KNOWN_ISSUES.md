# GODSEVER — Known issues and unverified features

Everything that did not meet its criterion, is known to be wrong, or was never tested. An entry is closed only with evidence (test, measurement, or the owner's statement), never by assumption. Closed entries stay in the list.

States: **OPEN** known problem or gap · **UNVERIFIED** built, but never tested in the way that counts · **CLOSED** with evidence.

## From Phase 1

| ID | State | What | Needed to close | Target |
|---|---|---|---|---|
| K-01 | UNVERIFIED | Click-to-photon latency (target 85 ms). Only software latency was measured: 12.3 ms on average at 60 Hz with V-Sync | High-speed camera | Phase 6 at the latest |
| K-02 | UNVERIFIED | Real gamepad. All bindings were tested with simulated events only | Someone plays with a gamepad | next build |
| K-03 | UNVERIFIED | Turkish keyboard layout, Alt+Tab in a real window | Manual check | next build |
| K-04 | UNVERIFIED | Moving platforms, mesh collision, aspect ratios wider than 16:9 | Tests when the content exists | Phase 9 |
| K-05 | UNVERIFIED | Other computers and graphics cards | External testers | Phase 6 to 15 |
| K-06 | OPEN | Camera does not widen in air combat to keep the ground shadow visible (Combat Design §12) | Implementation | Phase 3 |
| K-07 | OPEN | While locked on, Kael covers the lower part of a target straight ahead | Camera offset, or owner accepts it | Phase 3 |
| K-08 | OPEN | Camera distance can jump by up to 0.99 m when passing a thin pillar | Better anticipation | Phase 6 |
| K-09 | OPEN | Some provisional camera constants are still in scripts | Move to `camera_config.tres` | Phase 3 |
| K-10 | OPEN | Freeing a node watched by GUT during a test sometimes hung a run. Cause unproven; the runner stops it after a time limit | Cause found | — |
| K-11 | OPEN | The repository exists only on the development computer | Remote or external backup (O-04) | now |
| K-12 | OPEN | Timing windows are exact to one tick, not to ±2%: one tick is already 17% of a 6-frame window at 60 Hz | None at 60 Hz; accepted reading of the criterion | — |
| K-13 | CLOSED 2026-12-29 | Moving around is enjoyable | Owner played the build and approved Phase 1 | — |

## From Phase 2

Filled at the end of the phase.
