import Tests.Cases

/-!
Compile-time checks: these run while `lake test` builds the test driver,
so a failing case fails the build.
-/

namespace LeanCents.Tests

open LeanCents

-- Every case evaluates to `true`.
#guard cases.all (·.2)

-- The headline examples, checked by the kernel (no `native_decide`).
example : amounts ((usd 10000).split 3) = [3334, 3333, 3333] := by decide
example : amounts ((usd (-10000)).split 3) = [-3334, -3333, -3333] := by decide
example : amounts ((usd 2).split 5) = [1, 1, 0, 0, 0] := by decide
example : (usd 5).divRound 2 .halfUp = usd 3 := by decide
example : (usd (-5)).divRound 2 .halfUp = usd (-3) := by decide
example : (usd 5).divRound 2 .halfEven = usd 2 := by decide
example : (usd (-5)).divRound 2 .halfEven = usd (-2) := by decide
example : amounts ((usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]) = [1, 0, 0, 0, 0, 0, 0, 0, 0, 9] := by decide
example : amounts ((usd 2).allocate [1, 1, 98]) = [1, 0, 1] := by decide
example : amounts ((usd 2).allocate [1, 1, 1, 1]) = [1, 0, 1, 0] := by decide
example : amounts ((usd 2).split 4) = [1, 1, 0, 0] := by decide
example : (usd 100).allocate? [] = none := rfl
example : (usd 100).allocate? [0, 0] = none := rfl
example : (usd 100).split? 0 = none := rfl
example : (usd 100).div? 0 .halfUp = none := rfl
example : (usd 10000).mulDiv 17 31 .halfEven = usd 5484 := by decide
example : (usd 10000).mulDiv 17 31 .halfUp = usd 5484 := by decide
example : (usd (-10000)).mulDiv 17 31 .halfEven = usd (-5484) := by decide
example : (usd 10000).mulDiv? 17 0 .halfEven = none := rfl
example : (usd 10).mulDiv 1 4 .halfEven = usd 2 := by decide
example : (usd 10).mulDiv 1 4 .halfUp = usd 3 := by decide
example : usd 150 + usd 250 = usd 400 := rfl

-- A variable divisor needs an explicit proof of positivity.
example (m : Money .USD) (k : Nat) (h : 0 < k) : Money.total (m.split k h) = m :=
  Money.total_split m k h

-- Splitting zero is covered by the symmetry theorem too.
example : (-(usd 0)).split 3 = ((usd 0).split 3).map (fun p => -p) :=
  Money.split_neg _ _ _

end LeanCents.Tests
