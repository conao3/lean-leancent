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
  let n := m.amount.natAbs
  let q := n / d
  let r := n % d
  let mag : Nat :=
    match mode with
    | .halfUp => if d ≤ 2 * r then q + 1 else q
    | .halfEven =>
      if d < 2 * r then q + 1
      else if 2 * r < d then q
      else if q % 2 = 0 then q else q + 1
  ⟨if 0 ≤ m.amount then (mag : Int) else -(mag : Int)⟩

private theorem divRound_eq_roundInt (m : Money c) (d : Nat) (mode : RoundingMode) (h : 0 < d) :
    m.divRound d mode h = ⟨mode.roundInt m.amount d⟩ := rfl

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
  simp only [divRound_eq_roundInt, neg_amount, RoundingMode.roundInt, Int.natAbs_neg]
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
  simp only [divRound_eq_roundInt, RoundingMode.roundInt, habs, roundNat_exact mode _ d h]
  by_cases hk : 0 ≤ k
  · rw [ite_eq_left (Int.mul_nonneg hk (Int.le_of_lt hd))]
    omega
  · have : ¬ 0 ≤ k * (d : Int) := by
      intro h'
      exact hk (Int.nonneg_of_mul_nonneg_left h' hd)
    rw [ite_eq_right this]
    omega

private theorem roundNat_cases (mode : RoundingMode) (n d : Nat) :
    (mode.roundNat n d = n / d ∧ 2 * (n % d) ≤ d) ∨
      (mode.roundNat n d = n / d + 1 ∧ d ≤ 2 * (n % d)) := by
  cases mode <;> simp only [RoundingMode.roundNat] <;> (repeat' split) <;> omega

private theorem two_natAbs_le (z : Int) (b : Nat) (h1 : -(b : Int) ≤ 2 * z) (h2 : 2 * z ≤ b) :
    2 * z.natAbs ≤ b := by
  rcases Int.natAbs_eq z with h | h <;> omega

private theorem roundNat_err (mode : RoundingMode) (n d : Nat) (h : 0 < d) :
    2 * ((mode.roundNat n d : Int) * d - n).natAbs ≤ d := by
  have hdm := Nat.div_add_mod n d
  have hr := Nat.mod_lt n h
  have e : ((n / d : Nat) : Int) * d = ((d * (n / d) : Nat) : Int) := by
    rw [Int.natCast_mul, Int.mul_comm]
  rcases roundNat_cases mode n d with ⟨hq, hle⟩ | ⟨hq, hle⟩
  · rw [hq, e]
    generalize d * (n / d) = P at *
    generalize n % d = r at *
    apply two_natAbs_le <;> omega
  · rw [hq, Int.natCast_add, Int.add_mul, e]
    generalize d * (n / d) = P at *
    generalize n % d = r at *
    apply two_natAbs_le <;> omega

private theorem roundInt_eq (mode : RoundingMode) (a : Int) (d : Nat) (h : 0 < d) :
    mode.roundInt a d = a.sign * (mode.roundNat a.natAbs d : Int) := by
  unfold RoundingMode.roundInt
  rcases Int.lt_trichotomy a 0 with ha | ha | ha
  · rw [ite_eq_right (by omega), Int.sign_eq_neg_one_of_neg ha]; omega
  · subst ha; simp [roundNat_zero mode d h]
  · rw [ite_eq_left (by omega), Int.sign_eq_one_of_pos ha]; omega

/-- **Rounding error**: the result times `d` is within `d / 2` of the original amount,
in both modes. -/
theorem divRound_error (m : Money c) (d : Nat) (mode : RoundingMode) (h : 0 < d) :
    2 * ((m.divRound d mode h).amount * d - m.amount).natAbs ≤ d := by
  rw [divRound_eq_roundInt]
  have he := roundNat_err mode m.amount.natAbs d h
  show 2 * (mode.roundInt m.amount d * d - m.amount).natAbs ≤ d
  unfold RoundingMode.roundInt
  by_cases ha : 0 ≤ m.amount
  · rw [ite_eq_left ha]
    rw [Int.natAbs_of_nonneg ha] at he
    exact he
  · rw [ite_eq_right ha]
    have hn : (m.amount.natAbs : Int) = -m.amount := by
      rw [← Int.natAbs_neg]; exact Int.natAbs_of_nonneg (by omega)
    rw [hn] at he
    have key : ∀ X : Int, -X - m.amount = -(X - -m.amount) := by intro X; omega
    rw [Int.neg_mul, key, Int.natAbs_neg]
    exact he

/-- **Tie rule of `halfUp`**: an exact half rounds away from zero. -/
theorem divRound_halfUp_tie (m : Money c) (d : Nat) (h : 0 < d)
    (ht : 2 * (m.amount.natAbs % d) = d) :
    (m.divRound d .halfUp h).amount = m.amount.sign * ((m.amount.natAbs / d + 1 : Nat) : Int) := by
  rw [divRound_eq_roundInt]
  have hr : RoundingMode.halfUp.roundNat m.amount.natAbs d = m.amount.natAbs / d + 1 := by
    simp only [RoundingMode.roundNat]; split <;> omega
  show RoundingMode.halfUp.roundInt m.amount d = _
  rw [roundInt_eq _ _ _ h, hr]

/-- **Tie rule of `halfEven`**: an exact half rounds to the even neighbour. -/
theorem divRound_halfEven_tie (m : Money c) (d : Nat) (h : 0 < d)
    (ht : 2 * (m.amount.natAbs % d) = d) :
    (m.divRound d .halfEven h).amount = m.amount.sign *
      ((if m.amount.natAbs / d % 2 = 0 then m.amount.natAbs / d else m.amount.natAbs / d + 1 :
        Nat) : Int) := by
  rw [divRound_eq_roundInt]
  have hr : RoundingMode.halfEven.roundNat m.amount.natAbs d =
      if m.amount.natAbs / d % 2 = 0 then m.amount.natAbs / d else m.amount.natAbs / d + 1 := by
    simp only [RoundingMode.roundNat]; rw [ite_eq_right (by omega), ite_eq_right (by omega)]
  show RoundingMode.halfEven.roundInt m.amount d = _
  rw [roundInt_eq _ _ _ h, hr]

/-- Multiply `m` by natural numerator `num` and divide by positive denominator `den`,
computing the exact product first and rounding once with `mode`:
for example, prorating `$100` for `17/31` of a month gives
`(usd 10000).mulDiv 17 31 .halfEven = usd 5484` (`$54.84`), rather than rounding daily first
(`$54.91`). The proof `0 < den` makes division by zero impossible; for a literal denominator
it is found automatically. -/
def mulDiv (m : Money c) (num den : Nat) (mode : RoundingMode) (h : 0 < den := by decide) :
    Money c :=
  (⟨m.amount * num⟩ : Money c).divRound den mode h

/-- Checked multiply-divide: `none` when `den = 0`. -/
def mulDiv? (m : Money c) (num den : Nat) (mode : RoundingMode) : Option (Money c) :=
  if h : 0 < den then some (m.mulDiv num den mode h) else none

theorem mulDiv?_zero (m : Money c) (num : Nat) (mode : RoundingMode) :
    m.mulDiv? num 0 mode = none := rfl

theorem mulDiv?_pos (m : Money c) (num den : Nat) (mode : RoundingMode) (h : 0 < den) :
    m.mulDiv? num den mode = some (m.mulDiv num den mode h) := by
  simp [mulDiv?, h]

/-- Sign symmetry: `(-m).mulDiv num den mode = -(m.mulDiv num den mode)`. -/
theorem mulDiv_neg (m : Money c) (num den : Nat) (mode : RoundingMode) (h : 0 < den) :
    (-m).mulDiv num den mode h = -(m.mulDiv num den mode h) := by
  simp only [mulDiv]
  have hneg : (⟨(-m).amount * num⟩ : Money c) = -⟨m.amount * num⟩ := by
    apply Money.ext
    simp [Int.neg_mul]
  rw [hneg, Money.divRound_neg]

/-- **Rounding error**: `m.mulDiv num den mode` is within half a minor unit of the exact
rational `m * num / den` in scaled integers, for both rounding modes. -/
theorem mulDiv_error (m : Money c) (num den : Nat) (mode : RoundingMode) (h : 0 < den) :
    2 * Int.natAbs ((m.mulDiv num den mode h).amount * (den : Int) - m.amount * (num : Int)) ≤
      den :=
  Money.divRound_error ⟨m.amount * num⟩ den mode h

/-- **Exactness**: when `m.amount * num = k * den`, `m.mulDiv num den mode` returns `⟨k⟩`
exactly in both rounding modes. -/
theorem mulDiv_exact (m : Money c) (num den : Nat) (k : Int) (mode : RoundingMode)
    (h : 0 < den) (hdiv : m.amount * (num : Int) = k * (den : Int)) :
    m.mulDiv num den mode h = ⟨k⟩ := by
  unfold mulDiv
  have hmk : (⟨m.amount * (num : Int)⟩ : Money c) = ⟨k * (den : Int)⟩ := by
    apply Money.ext; exact hdiv
  rw [hmk]
  exact Money.divRound_exact k den mode h

end Money

end LeanCents
