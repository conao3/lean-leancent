import Lean
import Leancent

/-!
Mixing currencies or passing a zero divisor / empty weights must fail at compile
time, and internal zero-divisor helpers must stay `private`. Checked while
`lake test` builds the test driver.
-/

namespace Leancent.Tests

open Lean Elab Command Meta
open Leancent

-- `fail_if_success` succeeds only if the inner tactic fails to elaborate.
example : True := by
  fail_if_success (have _x : Money .USD := usd 1 + jpy 1)
  fail_if_success (have _x : Money .JPY := usd 1 + jpy 1)
  fail_if_success (have _x : Money .USD := usd 1 - jpy 1)
  fail_if_success (have _x : Money .USD := Money.total [usd 1, jpy 1])
  fail_if_success (have _x : Money .USD := jpy 1)
  fail_if_success (have _x : Money .USD := (usd 1).split 0 |>.head!)
  fail_if_success (have _x : Money .USD := (usd 1).divRound 0 .halfUp)
  fail_if_success (have _x : Money .USD := (usd 1).mulDiv 17 0 .halfUp)
  fail_if_success (have _x : Money .USD := (usd 1).mulDiv 17 0 .halfEven)
  fail_if_success (have _x : List (Money .USD) := (usd 1).allocate [])
  fail_if_success (have _x : List (Money .USD) := (usd 1).allocate [0, 0])
  -- The internal helpers that accept a zero divisor are private.
  fail_if_success (have _x := Leancent.splitNat 1 0)
  fail_if_success (have _x := Leancent.splitInt 1 0)
  fail_if_success (have _x := RoundingMode.roundNat .halfUp 1 0)
  fail_if_success (have _x := RoundingMode.roundInt .halfUp 1 0)
  fail_if_success (have _x := Leancent.allocGo 1 0 0 [])
  fail_if_success (have _x := Leancent.allocNat 1 [0])
  fail_if_success (have _x := Leancent.allocInt 1 [0])
  trivial

-- The same-currency versions are accepted.
example : True := by
  have _a : Money .USD := usd 1 + usd 1
  have _b : Money .JPY := jpy 1 - jpy 1
  trivial

-- Exact diagnostics reported for mixed currency addition and zero-divisor / empty-weight calls.
/--
error: failed to synthesize instance of type class
  HAdd (Money Currency.USD) (Money Currency.JPY) ?m.7

Hint: Type class instance resolution failures can be inspected with the `set_option trace.Meta.synthInstance true` command.
-/
#guard_msgs in
#check usd 1 + jpy 1

/--
error: could not synthesize default value for parameter '_h' using tactics
---
error: Tactic `decide` proved that the proposition
  0 < 0
is false
-/
#guard_msgs in
example := (usd 1).split 0

/--
error: could not synthesize default value for parameter '_h' using tactics
---
error: Tactic `decide` proved that the proposition
  0 < 0
is false
-/
#guard_msgs in
example := (usd 1).divRound 0 .halfUp

/--
error: could not synthesize default value for parameter 'h' using tactics
---
error: Tactic `decide` proved that the proposition
  0 < 0
is false
-/
#guard_msgs in
example := (usd 1).mulDiv 17 0 .halfEven

/--
error: could not synthesize default value for parameter '_h' using tactics
---
error: Tactic `decide` proved that the proposition
  0 < [].sum
is false
-/
#guard_msgs in
example := (usd 1).allocate []

private def hasPositiveGuard (xs : Array Expr) (operand : Expr) : MetaM Bool := do
  let expected ← mkAppM ``LT.lt #[mkNatLit 0, operand]
  xs.anyM fun x => do
    let ty := (← inferType x).consumeTypeAnnotations
    return (← isDefEq ty expected)

-- A positive numerator cannot justify a zero denominator.
run_cmd liftTermElabM do
  let probe ← Term.elabType (← `(∀ (num den : Nat), 0 < num → Nat))
  forallTelescope probe fun xs _ => do
    if ← hasPositiveGuard xs xs[1]! then
      throwError "accepted a numerator guard for the denominator"

-- Metaprogramming boundary audit:
-- (1) All zero-divisor helpers exist in the environment and are strictly `private`
--     (so neither removing `private` nor renaming a helper silently passes).
-- (2) Every public `Leancent` definition taking `Nat` or `List Nat` either requires an
--     explicit positivity proof (`0 < ...`) or is in the checked/constructor allowlist.
run_cmd liftTermElabM do
  let env ← getEnv
  let requiredPrivateHelpers : List Name := [
    `Leancent.splitNat,
    `Leancent.splitInt,
    `Leancent.RoundingMode.roundNat,
    `Leancent.RoundingMode.roundInt,
    `Leancent.allocGo,
    `Leancent.allocNat,
    `Leancent.allocInt,
    `Leancent.Money.floors,
    `Leancent.Money.residues,
    `Leancent.Money.winners,
    `Leancent.Money.distribute
  ]
  for target in requiredPrivateHelpers do
    if env.contains target then
      throwError "zero-divisor helper '{target}' leaked as a public declaration"
    let mut foundPrivate := false
    for (declName, cinfo) in env.constants.toList do
      if isPrivateName declName && privateToUserName declName == target then
        if let .defnInfo _ := cinfo then
          foundPrivate := true
    if !foundPrivate then
      throwError "expected private zero-divisor helper '{target}' not found in environment"

  let natAllowlist : List Name := [
    ``Leancent.Money.div?,
    ``Leancent.Money.mulDiv?,
    ``Leancent.Money.split?,
    ``Leancent.Money.allocate?,
    ``Leancent.Money.allocateLargest?,
    ``Leancent.Bindings.div?,
    ``Leancent.Bindings.mulDiv?,
    ``Leancent.Bindings.split?,
    ``Leancent.Bindings.allocate?,
    ``Leancent.Bindings.mkRate
  ]
  let auxSuffixes : List String := ["ctorElim", "ctorElimType", "ofNat", "noConfusion", "repr"]
  let mut verifiedGuarded : Array Name := #[]
  for (declName, cinfo) in env.constants.toList do
    if !isPrivateName declName && !declName.isInternalDetail &&
        (`Leancent).isPrefixOf declName && !(`Leancent.Tests).isPrefixOf declName then
      let isInst ← isInstance declName
      let lastStr := match declName with | .str _ s => s | _ => ""
      if !isInst && !auxSuffixes.contains lastStr then
        if let .defnInfo di := cinfo then
          if natAllowlist.contains declName then continue
          let guarded ← forallTelescopeReducing di.type fun xs body => do
            if ← isProp body then return false
            let mut found := false
            for x in xs do
              let ty ← whnf (← inferType x)
              let operand ←
                if ty.isConstOf ``Nat then
                  -- mulDiv's numerator is allowed to be zero.
                  if declName == ``Leancent.Money.mulDiv && (← x.fvarId!.getUserName) == `num then
                    continue
                  pure x
                else if ty.isAppOfArity ``List 1 && ty.appArg!.isConstOf ``Nat then
                  mkAppM ``List.sum #[x]
                else
                  continue
              unless ← hasPositiveGuard xs operand do
                throwError "'{declName}' lacks a positivity proof for {operand}"
              found := true
            return found
          if guarded then verifiedGuarded := verifiedGuarded.push declName
  for expected in [``Leancent.Money.divRound, ``Leancent.Money.mulDiv, ``Leancent.Money.split,
      ``Leancent.Money.allocate, ``Leancent.Money.allocateLargest] do
    if !verifiedGuarded.contains expected then
      throwError "expected guarded definition '{expected}' was not verified by positivity-proof audit"

end Leancent.Tests
