# Development

- `LeanCents/Basic.lean`: currencies, `Money`, same-currency arithmetic and formatting.
- `LeanCents/Rounding.lean`: `Money.divRound` and `Money.div?` with `halfEven` and `halfUp`.
- `LeanCents/Split.lean`: `Money.split` and `Money.split?` with the conservation proofs.
- `LeanCents/Allocate.lean`: `Money.allocate` and `Money.allocate?` by natural-number weights.
- `LeanCents/Percent.lean`: `Rate` (decimal literals such as `8.25`) and `Money.percent`.
- `Tests/`: compile-time checks (`#guard`, `decide`, `fail_if_success`, `#guard_msgs`,
  `#print axioms`) and the runtime cases run by `lake test`.

Use the Lean version pinned in `lean-toolchain` and keep the library free of external Lake
dependencies. Keep the helpers that accept a zero divisor (`splitNat`, `splitInt`,
`RoundingMode.roundNat`, `RoundingMode.roundInt`, `allocGo`, `allocNat`, `allocInt`) and their
lemmas `private`, so that callers only reach them through `Money.split`, `Money.divRound` and
`Money.allocate`, which demand positive divisors or weight sums.

## Verification

Run `nix develop -c make check` and `nix build` before committing.

- `make check`: `treefmt --ci`, `lake build --wfail`, leankeel and `lake test`.
- leankeel checks the library and the tests under the six deny rules in `leankeel.toml`
  (`hasSorry`, `customAxiom`, `nonStandardAxiom`, `unsafeDecl`, `externDecl`, `implementedBy`).
- `lake test` builds `Tests`, which fails the build when a case, a type-error check or an axiom
  check fails, then runs the runtime cases.
- `nix build` runs `lake build --wfail` and `lake test`; `nix run` runs the test driver.
- `nix flake check` checks formatting with nixfmt.

## Proof scope

Proved for every amount and every positive divisor:

- `Money.total_split`, `Money.length_split`, `Money.split?_spec`: a split keeps the total and has
  exactly `k` parts.
- `Money.split_neg`: splitting `-m` negates every part, zero included.
- `Money.divRound_neg`: both rounding modes are symmetric around zero.
- `Money.divRound_exact`: an exact multiple divides exactly in both modes.
- `Money.split?_zero`, `Money.div?_zero`: the checked versions reject `0`.
- `Money.split_fair`, `Money.split_nonneg`, `Money.split_eq_replicate_append`: parts differ by
  at most 1, keep the sign of a non-negative amount, and the remainder goes to the first parts.
- `Money.divRound_error`: `2 * |result * d - m| ≤ d` in both modes (nearest value).
- `Money.divRound_halfUp_tie`, `Money.divRound_halfEven_tie`: the tie rule of each mode.
- `Money.total_allocate`, `Money.length_allocate`, `Money.allocate?_spec`: an allocation keeps
  the total and has one part per weight, for every amount and weights with a positive sum.
- `Money.allocate_quota`, `Money.allocate_neg`, `Money.allocate_nonneg`,
  `Money.allocate_zero_weight`: every allocated share is strictly within one minor unit of its
  exact proportional share (`|p * W - m * w| < W`), negation is symmetric, non-negative amounts
  stay non-negative, and zero weights receive `0`.
- `Money.allocate?_nil`, `Money.allocate?_zero_sum`: the checked version rejects empty and
  all-zero weight lists.

These properties are also tested in `Tests/Cases.lean` and `Tests/Static.lean`.

## Mutation audit

A leanassay audit (`#assay Money.split using Money.total_split Money.length_split
Money.split_neg` and `#assay Money.divRound using Money.divRound_neg Money.divRound_exact`, with
leanassay at `c389ff7ba9d3734f2771d0a64c3ec238ed9cb799`) was tried in a separate `audit/` Lake
package and is not kept:

- `#assay` mutates only the body of the function it names. `Money.split` and `Money.divRound`
  delegate to the private helpers, so it produced 0 mutants for `Money.split` and 1 for
  `Money.divRound`, and could not reach the allocation or rounding logic.
- The private helpers cannot be named from another package, so they cannot be audited without
  making them public, which this library avoids.
- `divRound_neg` killed no mutant, and the two files clashed on a derived instance when built
  together, so `lake -d audit build --wfail` failed.

An audit would need theorems that pin the rounding result (nearest value, tie rule) and the
allocation order, stated on a public definition that carries the logic itself.
