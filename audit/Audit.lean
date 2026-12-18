import Assay
import LeanCents

open LeanCents

set_option assay.failOnHole true

/-!
Mutation audit of `Money.divRound`, `Money.split`, `Money.allocate`, `Money.percent`, and
`Money.mulDiv` using leanassay.

All seven `#assay` commands live in one file so leanassay derives `Repr`, `DecidableEq`,
`Arbitrary`, and `Shrinkable` instances once without cross-file instance clashes.

Three proved theorems are intentionally omitted from the `using` lists because none of the
generated syntactic mutants violate them (they hold structurally on the `Nat`-magnitude bodies,
which would otherwise trigger leanassay's zero-kill warning under `--wfail`):
- `Money.split_nonneg` (shares are constructed from `Nat` magnitudes multiplied by `m.amount.sign`)
- `Money.length_allocate` (`List.foldl` emits one element per weight in every body edit)
- `Money.allocate_nonneg` (shares are constructed from `Nat` magnitudes multiplied by `m.amount.sign`)
-/

#assay Money.divRound using
  Money.divRound_neg
  Money.divRound_exact
  Money.divRound_error
  Money.divRound_halfUp_tie
  Money.divRound_halfEven_tie

#assay Money.split using
  Money.total_split
  Money.length_split
  Money.split_neg
  Money.split_fair
  Money.split_eq_replicate_append

#assay Money.allocate using
  Money.total_allocate
  Money.allocate_neg
  Money.allocate_quota
  Money.allocate_zero_weight
  Money.total_take_allocate

set_option assay.maxSize 200 in
#assay Money.percent using
  Money.percent_neg
  Money.percent_error
  Money.percent_100

set_option assay.maxSize 200 in
#assay Money.mulDiv using
  Money.mulDiv_neg
  Money.mulDiv_error
  Money.mulDiv_exact

#assay Bindings.add? using Bindings.add?_spec
#assay Bindings.sub? using Bindings.sub?_spec
