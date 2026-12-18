import LeanCents

/-!
The main theorems use only Lean's standard axioms (no `sorry`, no custom
axioms, no `Lean.ofReduceBool`). Checked while `lake test` builds.
-/

open LeanCents

/-- info: 'LeanCents.Money.total_split' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.total_split

/-- info: 'LeanCents.Money.length_split' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.length_split

/-- info: 'LeanCents.Money.split?_spec' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.split?_spec

/-- info: 'LeanCents.Money.split_neg' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.split_neg

/-- info: 'LeanCents.Money.divRound_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_neg

/-- info: 'LeanCents.Money.divRound_exact' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_exact

/-- info: 'LeanCents.Money.split_fair' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.split_fair

/-- info: 'LeanCents.Money.split_nonneg' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.split_nonneg

/-- info: 'LeanCents.Money.split_eq_replicate_append' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.split_eq_replicate_append

/-- info: 'LeanCents.Money.divRound_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_error

/-- info: 'LeanCents.Money.divRound_halfUp_tie' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_halfUp_tie

/-- info: 'LeanCents.Money.divRound_halfEven_tie' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_halfEven_tie

/-- info: 'LeanCents.Money.total_allocate' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.total_allocate

/-- info: 'LeanCents.Money.length_allocate' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.length_allocate

/-- info: 'LeanCents.Money.allocate?_spec' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_spec

/-- info: 'LeanCents.Money.allocate_neg' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_neg

/-- info: 'LeanCents.Money.allocate_nonneg' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_nonneg

/-- info: 'LeanCents.Money.allocate_quota' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_quota

/-- info: 'LeanCents.Money.allocate_zero_weight' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_zero_weight

/-- info: 'LeanCents.Money.total_take_allocate' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.total_take_allocate

/-- info: 'LeanCents.Money.allocate?_pos' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_pos

/-- info: 'LeanCents.Money.total_amount' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.total_amount

/-- info: 'LeanCents.Bindings.total?_eq_some_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Bindings.total?_eq_some_iff

/-- info: 'LeanCents.Bindings.total?_eq_none_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.total?_eq_none_iff

/-- info: 'LeanCents.Money.percent_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_neg

/-- info: 'LeanCents.Money.percent_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_error

/-- info: 'LeanCents.Money.percent_one_hundred' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_one_hundred

/-- info: 'LeanCents.Money.percent_100' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_100

/-- info: 'LeanCents.Money.percent_eq_mulDiv' does not depend on any axioms -/
#guard_msgs in #print axioms Money.percent_eq_mulDiv

/-- info: 'LeanCents.Money.mulDiv_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_neg

/-- info: 'LeanCents.Money.mulDiv_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_error

/-- info: 'LeanCents.Money.mulDiv_exact' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_exact

/-- info: 'LeanCents.Money.mulDiv?_zero' does not depend on any axioms -/
#guard_msgs in #print axioms Money.mulDiv?_zero

/-- info: 'LeanCents.Money.mulDiv?_pos' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.mulDiv?_pos

/-- info: 'LeanCents.Bindings.add?_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.add?_spec

/-- info: 'LeanCents.Bindings.sub?_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.sub?_spec
