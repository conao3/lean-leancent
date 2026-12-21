import Leanassay
import Leancent

open Leancent

set_option assay.failOnHole true

/-!
Mutation audit of `Money.divRound`, `Money.split`, `Money.allocate`, `Money.percent`,
`Money.mulDiv`, and the currency-tagged `Bindings` operations using leanassay.

All twelve `#assay` commands live in one file so leanassay derives `Repr`, `DecidableEq`,
`Arbitrary`, and `Shrinkable` instances once without cross-file instance clashes.

`Bindings.div?`, `Bindings.mulDiv?`, `Bindings.split?`, `Bindings.allocate?`, and
`Bindings.percent` are one-call delegations to private currency-lifting helpers over the audited
`Money` functions, so leanassay generates only whole-body replacement mutants for them. Their
`_eq` and `_eq_none_iff` theorems kill those mutants. The `_spec` theorems state the delegated
properties but take a `= some` hypothesis that random inputs rarely satisfy, so they report `?`
on mutants already killed by the equations.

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

#assay Bindings.div? using
  Bindings.div?_eq
  Bindings.div?_eq_none_iff
  Bindings.div?_spec

#assay Bindings.mulDiv? using
  Bindings.mulDiv?_eq
  Bindings.mulDiv?_eq_none_iff
  Bindings.mulDiv?_spec

#assay Bindings.split? using
  Bindings.split?_eq
  Bindings.split?_eq_none_iff
  Bindings.split?_spec

#assay Bindings.allocate? using
  Bindings.allocate?_eq
  Bindings.allocate?_eq_none_iff
  Bindings.allocate?_spec

#assay Bindings.percent using
  Bindings.percent_eq
  Bindings.percent_spec
  Bindings.percent_eq_mulDiv?
  Bindings.percent_100
