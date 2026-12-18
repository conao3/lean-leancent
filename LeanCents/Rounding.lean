import LeanCents.Basic

/-!
# LeanCents.Rounding

Division of an amount by a positive integer with an explicit rounding mode.

Rounding is defined on the magnitude and the sign is reapplied, so every
mode is symmetric around zero:

* `halfUp`   : ties go away from zero (`2.5 → 3`, `-2.5 → -3`).
* `halfEven` : ties go to the even neighbour (`2.5 → 2`, `3.5 → 4`,
               `-2.5 → -2`).

Non-ties round to the nearest integer in both modes.
-/

namespace LeanCents

/-- Rounding mode used when a division is not exact. -/
inductive RoundingMode where
  /-- Round half to even (banker's rounding). -/
  | halfEven
  /-- Round half away from zero. -/
  | halfUp
  deriving DecidableEq, Repr, Inhabited

namespace RoundingMode

/-- Round `n / d` for natural numbers `n` and `d > 0`. Internal: callers go
through `Money.divRound`, which demands `0 < d`. -/
private def roundNat (mode : RoundingMode) (n d : Nat) : Nat :=
  let q := n / d
  let r := n % d
  match mode with
  | halfUp => if d ≤ 2 * r then q + 1 else q
  | halfEven =>
    if d < 2 * r then q + 1
    else if 2 * r < d then q
    else if q % 2 = 0 then q else q + 1

/-- Round `a / d` for an integer `a` and `d > 0`, symmetrically around zero. -/
private def roundInt (mode : RoundingMode) (a : Int) (d : Nat) : Int :=
  if 0 ≤ a then (mode.roundNat a.natAbs d : Int)
  else -(mode.roundNat a.natAbs d : Int)

end RoundingMode

namespace Money

variable {c : Currency}

/-- Divide by a positive divisor `d`, rounding with `mode`.
The proof `0 < d` makes division by zero impossible; for a literal divisor it
is found automatically (`(usd 5).divRound 2 .halfUp`). -/
def divRound (m : Money c) (d : Nat) (mode : RoundingMode) (_h : 0 < d := by decide) :
    Money c :=
  ⟨mode.roundInt m.amount d⟩

/-- Checked division: `none` when the divisor is `0`. -/
def div? (m : Money c) (d : Nat) (mode : RoundingMode) : Option (Money c) :=
  if h : 0 < d then some (m.divRound d mode h) else none

theorem div?_zero (m : Money c) (mode : RoundingMode) : m.div? 0 mode = none := rfl

theorem div?_pos (m : Money c) (d : Nat) (mode : RoundingMode) (h : 0 < d) :
    m.div? d mode = some (m.divRound d mode h) := by
  simp [div?, h]

private theorem roundNat_zero (mode : RoundingMode) (d : Nat) (h : 0 < d) :
    mode.roundNat 0 d = 0 := by
  cases mode <;> simp only [RoundingMode.roundNat, Nat.zero_div, Nat.zero_mod, Nat.mul_zero] <;>
    (repeat' split) <;> omega

private theorem roundNat_exact (mode : RoundingMode) (n d : Nat) (h : 0 < d) :
    mode.roundNat (n * d) d = n := by
  have hmod : (n * d) % d = 0 := Nat.mul_mod_left _ _
  have hdiv : (n * d) / d = n := Nat.mul_div_cancel _ h
  cases mode <;> simp only [RoundingMode.roundNat, hmod, hdiv, Nat.mul_zero] <;>
    (repeat' split) <;> omega

/-- Rounding is symmetric: dividing `-m` gives the negation of dividing `m`. -/
theorem divRound_neg (m : Money c) (d : Nat) (mode : RoundingMode) (h : 0 < d) :
    (-m).divRound d mode h = -(m.divRound d mode h) := by
  ext
  simp only [divRound, neg_amount, RoundingMode.roundInt, Int.natAbs_neg]
  by_cases h1 : 0 < m.amount
  · rw [ite_eq_right (by omega), ite_eq_left (by omega)]
  · by_cases h2 : m.amount = 0
    · rw [h2]
      simp [roundNat_zero mode d h]
    · rw [ite_eq_left (by omega), ite_eq_right (by omega), Int.neg_neg]

/-- Dividing an exact multiple gives the exact quotient, in every mode. -/
theorem divRound_exact (k : Int) (d : Nat) (mode : RoundingMode) (h : 0 < d) :
    (⟨k * d⟩ : Money c).divRound d mode h = ⟨k⟩ := by
  ext
  have habs : (k * (d : Int)).natAbs = k.natAbs * d := by
    simp [Int.natAbs_mul]
  have hd : (0 : Int) < d := by exact_mod_cast h
  simp only [divRound, RoundingMode.roundInt, habs, roundNat_exact mode _ d h]
  by_cases hk : 0 ≤ k
  · rw [ite_eq_left (Int.mul_nonneg hk (Int.le_of_lt hd))]
    omega
  · have : ¬ 0 ≤ k * (d : Int) := by
      intro h'
      exact hk (Int.nonneg_of_mul_nonneg_left h' hd)
    rw [ite_eq_right this]
    omega

end Money

end LeanCents
