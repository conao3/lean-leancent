import Lean
import Leancent

/-!
Every theorem in `Leancent` uses only Lean's standard axioms (`propext`,
`Classical.choice`, `Quot.sound`). Checked individually via `#print axioms` and
exhaustively across the `Leancent` namespace via `Lean.collectAxioms` while
`lake test` builds.
-/

open Lean Elab Command
open Leancent

/-- info: 'Leancent.Money.ext' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.ext

/-- info: 'Leancent.Money.total_split' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.total_split

/-- info: 'Leancent.Money.length_split' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.length_split

/-- info: 'Leancent.Money.split?_zero' does not depend on any axioms -/
#guard_msgs in #print axioms Money.split?_zero

/-- info: 'Leancent.Money.split?_pos' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.split?_pos

/-- info: 'Leancent.Money.split?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.split?_spec

/-- info: 'Leancent.Money.split_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.split_neg

/-- info: 'Leancent.Money.div?_zero' does not depend on any axioms -/
#guard_msgs in #print axioms Money.div?_zero

/-- info: 'Leancent.Money.div?_pos' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.div?_pos

/-- info: 'Leancent.Money.divRound_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_neg

/-- info: 'Leancent.Money.divRound_exact' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_exact

/-- info: 'Leancent.Money.split_fair' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.split_fair

/-- info: 'Leancent.Money.split_nonneg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.split_nonneg

/-- info: 'Leancent.Money.split_eq_replicate_append' depends on axioms: [propext, Classical.choice] -/
#guard_msgs in #print axioms Money.split_eq_replicate_append

/-- info: 'Leancent.Money.divRound_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_error

/-- info: 'Leancent.Money.divRound_halfUp_tie' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_halfUp_tie

/-- info: 'Leancent.Money.divRound_halfEven_tie' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.divRound_halfEven_tie

/-- info: 'Leancent.Money.total_allocate' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.total_allocate

/-- info: 'Leancent.Money.length_allocate' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.length_allocate

/-- info: 'Leancent.Money.allocate?_nil' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_nil

/-- info: 'Leancent.Money.allocate?_zero_sum' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_zero_sum

/-- info: 'Leancent.Money.allocate?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_spec

/-- info: 'Leancent.Money.allocate_neg' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_neg

/-- info: 'Leancent.Money.allocate_nonneg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_nonneg

/-- info: 'Leancent.Money.allocate_quota' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_quota

/-- info: 'Leancent.Money.allocate_zero_weight' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate_zero_weight

/-- info: 'Leancent.Money.total_take_allocate' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.total_take_allocate

/-- info: 'Leancent.Money.allocate?_pos' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.allocate?_pos

/-- info: 'Leancent.Money.total_amount' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.total_amount

/-- info: 'Leancent.Bindings.total?_eq_some_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms Bindings.total?_eq_some_iff

/-- info: 'Leancent.Bindings.total?_eq_none_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.total?_eq_none_iff

/-- info: 'Leancent.Rate.ten_pow_pos' does not depend on any axioms -/
#guard_msgs in #print axioms Rate.ten_pow_pos

/-- info: 'Leancent.Money.percent_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_neg

/-- info: 'Leancent.Money.percent_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_error

/-- info: 'Leancent.Money.percent_one_hundred' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_one_hundred

/-- info: 'Leancent.Money.percent_100' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.percent_100

/-- info: 'Leancent.Money.percent_eq_mulDiv' does not depend on any axioms -/
#guard_msgs in #print axioms Money.percent_eq_mulDiv

/-- info: 'Leancent.Money.mulDiv_neg' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_neg

/-- info: 'Leancent.Money.mulDiv_error' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_error

/-- info: 'Leancent.Money.mulDiv_exact' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Money.mulDiv_exact

/-- info: 'Leancent.Money.mulDiv?_zero' does not depend on any axioms -/
#guard_msgs in #print axioms Money.mulDiv?_zero

/-- info: 'Leancent.Money.mulDiv?_pos' depends on axioms: [propext] -/
#guard_msgs in #print axioms Money.mulDiv?_pos

/-- info: 'Leancent.Bindings.add?_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.add?_spec

/-- info: 'Leancent.Bindings.sub?_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.sub?_spec

/-- info: 'Leancent.Bindings.div?_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.div?_eq

/-- info: 'Leancent.Bindings.div?_eq_none_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms Bindings.div?_eq_none_iff

/-- info: 'Leancent.Bindings.div?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.div?_spec

/-- info: 'Leancent.Bindings.mulDiv?_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.mulDiv?_eq

/-- info: 'Leancent.Bindings.mulDiv?_eq_none_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms Bindings.mulDiv?_eq_none_iff

/-- info: 'Leancent.Bindings.mulDiv?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.mulDiv?_spec

/-- info: 'Leancent.Bindings.split?_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.split?_eq

/-- info: 'Leancent.Bindings.split?_eq_none_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms Bindings.split?_eq_none_iff

/-- info: 'Leancent.Bindings.split?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.split?_spec

/-- info: 'Leancent.Bindings.allocate?_eq' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.allocate?_eq

/-- info: 'Leancent.Bindings.allocate?_eq_none_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.allocate?_eq_none_iff

/-- info: 'Leancent.Bindings.allocate?_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.allocate?_spec

/-- info: 'Leancent.Bindings.percent_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.percent_eq

/-- info: 'Leancent.Bindings.percent_spec' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.percent_spec

/-- info: 'Leancent.Bindings.percent_eq_mulDiv?' depends on axioms: [propext] -/
#guard_msgs in #print axioms Bindings.percent_eq_mulDiv?

/-- info: 'Leancent.Bindings.percent_100' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.percent_100

/-- info: 'Leancent.Bindings.mkMoney_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.mkMoney_eq

/-- info: 'Leancent.Bindings.mkMoney_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.mkMoney_spec

/-- info: 'Leancent.Bindings.usd_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.usd_eq

/-- info: 'Leancent.Bindings.usd_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.usd_spec

/-- info: 'Leancent.Bindings.jpy_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.jpy_eq

/-- info: 'Leancent.Bindings.jpy_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.jpy_spec

/-- info: 'Leancent.Bindings.zero_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.zero_eq

/-- info: 'Leancent.Bindings.zero_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.zero_spec

/-- info: 'Leancent.Bindings.neg_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.neg_eq

/-- info: 'Leancent.Bindings.neg_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.neg_spec

/-- info: 'Leancent.Bindings.neg_neg' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.neg_neg

/-- info: 'Leancent.Bindings.format_eq' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Bindings.format_eq

/-- info: 'Leancent.Bindings.mkRate_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.mkRate_eq

/-- info: 'Leancent.Bindings.mkRate_spec' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.mkRate_spec

/-- info: 'Leancent.Bindings.currencyCode_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.currencyCode_eq

/-- info: 'Leancent.Bindings.currencyDecimals_eq' does not depend on any axioms -/
#guard_msgs in #print axioms Bindings.currencyDecimals_eq

-- Exhaustive metaprogramming check across all theorems in the `Leancent` namespace
-- (including newly added public and private theorems).
run_cmd liftCoreM do
  let env ← getEnv
  let allowedAxioms : List Name := [``propext, ``Classical.choice, ``Quot.sound]
  let mut publicThmCount : Nat := 0
  for (declName, cinfo) in env.constants.toList do
    let userName := if isPrivateName declName then privateToUserName declName else declName
    if (`Leancent).isPrefixOf userName && !(`Leancent.Tests).isPrefixOf userName then
      if let .thmInfo _ := cinfo then
        if !isPrivateName declName && !declName.isInternalDetail then
          publicThmCount := publicThmCount + 1
        let axs ← collectAxioms declName
        for ax in axs do
          if !allowedAxioms.contains ax then
            throwError "theorem '{declName}' depends on non-standard axiom '{ax}'"
  if publicThmCount < 50 then
    throwError "unexpectedly few public Leancent theorems audited: {publicThmCount}"
