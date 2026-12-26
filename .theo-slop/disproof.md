# Stage 2 independent disproof

Reviewed `649fa0249f34b4cde5c400a1a5ac9fd6c7224ff5`. All four findings survived. None were disproved or vetoed. Two affect test coverage and two identify dead logic.

## A1 survived | The positivity audit accepts unrelated inequalities

`Tests/TypeErrors.lean:137-164`

Tests.lean imports this audit. The privacy scan checks names independently. In the public definition scan, hasNat and hasLt accumulate independently across the telescope. For a public Leancent.auditProbe (d : Nat) (_h : 1 < 2) : Nat outside the allowlist, d sets the first flag and the proof sets the second. The result is data. Removing that proof reaches the error. Even 0 < num would wrongly pass for a denominator den. The final expected-name loop only checks membership.

Test the actual operand and zero, including a wrong-variable negative control. Preserve divRound's d, split's k, mulDiv's den (num may be zero), and ws.sum for allocate and allocateLargest. All five currently have correct default proofs. This is a test gap only.

## A2 survived | The CLI tests accept incorrect output

`scripts/test-tools.sh:10-22,59-62`

Main.lean renders all shares or all account rows on stdout. I sourced the actual fail and expect functions and substituted zero-exit printf commands. The split accepted "11 1 0 99", allocation accepted "0 -1 0 4", and the expected ledger followed by an extra row passed. A split printed only on stderr passed too. The control "1 0 1" failed. Merging streams and matching a substring explains all five outcomes. Tests/Ledger.lean checks values independently of CLI rendering.

Compare complete stdout for these three successes with exit status zero. Preserve diagnostic substring checks and the metadata checks with empty search strings. Keep CLI output unchanged.

## A3 survived | Eight empty-array failures are unreachable

`ParityMain.lean:117-283`

I matched each private check function to its sole dispatch and checked the JSON lengths against expectedCategoryCounts. Counts are allocate 14, arithmetic 6, div 12, format 12, mulDiv 14, percent 13, split 5 and total 5. All 81 cases are accounted for. runFixture validates every count before dispatch. Both reads use getArr on the same immutable root and key. A missing key, wrong type or empty array fails earlier. scripts/test-tools.sh checks category mismatch and does not depend on the local messages.

Only the eight cases.isEmpty branches are dead. Retain exact counts, both totals, uniqueness, result checks and all host suites. Reassess if any helper gains another caller.

## A4 survived | The negative split has one expected value

`site/scripts/test-browser.mjs:164-207`

The loop visits English and Japanese. After preset(3, "even"), shares() joins data-share values. Both branches yield exactly "-334,-333,-333". The comparison reads a local string without side effects. Nearby locale-dependent expectations differ.

Remove only the duplicate conditional. Keep the assertion in both iterations and all synchronization. This is dead logic with no claimed speed gain.

## Scope and verification

Only audit.json IDs count toward the verdicts. The pinned commit adds six audit files to the baseline. Leancent.lean exports the library separately from Tests, Main and ParityMain. No library declaration, proof, generated binding, consumer or fixture change is needed.

Victim-Sleep Veto applies to all victim waits. No sleep removal was proposed. Keep the browser's conditional 50 ms polling, frame waits and timeout guards. No duplicate test removal is justified.

CI dry runs of the four Make invocations in ci.yml confirmed four npm ci and uv sync pairs. GNU Make -o bootstrap-bindings skips that work for test-diff. The 0.984 s estimate covers local npm only. Consumer package installs are separate in scripts/test-consumers.sh. No verified job timing or artifact comparison supports a workflow change here.

Recomputing the ten paired log ratios in 10wh.md gives geometric means and 95% lower endpoints of 82.231x and 80.082x for Ledger.balances, 38.676x and 38.057x for Money.allocateLargest?. Ledger.credit scans accounts and distribute scans and erases residues. The fixed-order prototypes cover one large input each. Do not infer general equivalence or approve a rewrite from those timings. Preserve first-seen zero rows, net_zero, input-order ties, sign, zero-sum rejection, conservation and quota.

Verification used source inspection, Bash controls, fixture and call-site checks, Make dry runs and timing recalculation. Nix, Lean and Lake were unavailable. The ten runs of 96 native and 81 parity cases in baseline.json are Stage 1 results. No independent native run or browser run is claimed.
