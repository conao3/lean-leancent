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
