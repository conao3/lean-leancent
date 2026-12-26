# Stage 1 audit of 7b334f771e854680cc9186d746850423e804f151

Four findings await independent verification. No production arithmetic defect was confirmed. The two medium findings concern test coverage.

| ID | Evidence | Suggested follow-up |
| --- | --- | --- |
| A1 | Tests/TypeErrors.lean accepts an unrelated proof of 1 < 2 even when a divisor may be zero. The control failed without the proof. | Match the proposition to the divisor or weight sum. |
| A2 | scripts/test-tools.sh accepts 11 1 0 99 for a split expected to print 1 1 0. | Check exact stdout for all three successful CLI examples. |
| A3 | ParityMain.lean rejected each empty category during count validation before any of the eight local empty-array checks. | Keep count validation centralized. |
| A4 | The browser test at line 207 uses identical expected shares in both locale branches. | Simplify the expression and preserve both runs. |

The JSON report includes locations, controls and reproduction details. No test purge is proposed. Static kernel examples, compiled runtime evaluation and cross-language parity exercise different paths even when inputs overlap. The browser's 50 ms pause polls a condition. Its animation-frame waits and timeout guard serve synchronization and failure detection. No unnecessary sleeps were identified. Victim processes were excluded.

The pinned Lean build with --wfail succeeded. All ten warm runs passed 96 native and 81 parity cases apiece, with zero observed flakes. Metadata and shell tool checks also passed. See baseline.json for timings, api-surface.before.txt for declarations, ci-wins.md for one CI estimate and 10wh.md for two native experiments. No implementation or test changes were made.

Portable Nix also passed make check in the development shell and the package build. Both used --option sandbox false because the VM denied setting a domain name during Nix sandbox setup.
