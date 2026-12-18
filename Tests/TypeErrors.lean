import LeanCents

/-!
Mixing currencies must be a type error. These checks run while `lake test`
builds the test driver: if mixing ever type-checks, the build fails.
-/

namespace LeanCents.Tests

open LeanCents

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
  fail_if_success (have _x := LeanCents.splitNat 1 0)
  fail_if_success (have _x := LeanCents.splitInt 1 0)
  fail_if_success (have _x := RoundingMode.roundNat .halfUp 1 0)
  fail_if_success (have _x := RoundingMode.roundInt .halfUp 1 0)
  fail_if_success (have _x := LeanCents.allocGo 1 0 0 [])
  fail_if_success (have _x := LeanCents.allocNat 1 [0])
  fail_if_success (have _x := LeanCents.allocInt 1 [0])
  trivial

-- The same-currency versions are accepted.
example : True := by
  have _a : Money .USD := usd 1 + usd 1
  have _b : Money .JPY := jpy 1 - jpy 1
  trivial

-- The exact error reported for a mixed addition.
/--
error: failed to synthesize instance of type class
  HAdd (Money Currency.USD) (Money Currency.JPY) ?m.7

Hint: Type class instance resolution failures can be inspected with the `set_option trace.Meta.synthInstance true` command.
-/
#guard_msgs in
#check usd 1 + jpy 1

end LeanCents.Tests
