import LeanCents.Rounding

/-!
# LeanCents.Percent

Percentages written as decimal literals. `Rate` keeps a literal such as `8.25`
exactly as `mantissa / 10 ^ exponent` (`⟨825, 2⟩`) through its `OfScientific`
instance, so no `Float` is involved. `Money.percent` rounds the result to a
minor unit with `Money.divRound`.
-/

namespace LeanCents

/-- An exact decimal rate `mantissa / 10 ^ exponent`. -/
structure Rate where
  mantissa : Nat
  exponent : Nat
  deriving DecidableEq, Repr, Inhabited

namespace Rate

instance : OfScientific Rate where
  ofScientific m s e := if s then ⟨m, e⟩ else ⟨m * 10 ^ e, 0⟩

instance {n : Nat} : OfNat Rate n := ⟨⟨n, 0⟩⟩

theorem ten_pow_pos : ∀ e : Nat, 0 < 10 ^ e
  | 0 => by decide
  | e + 1 => by rw [Nat.pow_succ]; exact Nat.mul_pos (ten_pow_pos e) (by decide)

end Rate

namespace Money

variable {c : Currency}

/-- `r` percent of `m`, rounded to a minor unit with `mode`:
`(usd 10000).percent 8.25 .halfEven = usd 825`. -/
def percent (m : Money c) (r : Rate) (mode : RoundingMode) : Money c :=
  (⟨m.amount * r.mantissa⟩ : Money c).divRound (100 * 10 ^ r.exponent) mode
    (Nat.mul_pos (by decide) (Rate.ten_pow_pos _))

/-- Percentage is symmetric under negation in both rounding modes. -/
theorem percent_neg (m : Money c) (r : Rate) (mode : RoundingMode) :
    (-m).percent r mode = -(m.percent r mode) := by
  simp only [percent]
  have hneg : (⟨(-m).amount * r.mantissa⟩ : Money c) = -⟨m.amount * r.mantissa⟩ := by
    apply Money.ext
    simp [Int.neg_mul]
  rw [hneg, Money.divRound_neg]

/-- Percentage rounds to a nearest minor unit: in scaled integers, the error is at most half a
minor unit (`100 * 10 ^ r.exponent / 2`) in both rounding modes. -/
theorem percent_error (m : Money c) (r : Rate) (mode : RoundingMode) :
    2 * Int.natAbs ((m.percent r mode).amount * (100 * 10 ^ r.exponent : Nat) -
      m.amount * (r.mantissa : Nat)) ≤ 100 * 10 ^ r.exponent :=
  Money.divRound_error ⟨m.amount * r.mantissa⟩ (100 * 10 ^ r.exponent) mode
    (Nat.mul_pos (by decide) (Rate.ten_pow_pos r.exponent))

/-- Any decimal representation of 100% (`mantissa = 100 * 10 ^ exponent`) is the identity. -/
theorem percent_one_hundred (m : Money c) (r : Rate) (mode : RoundingMode)
    (hr : r.mantissa = 100 * 10 ^ r.exponent) :
    m.percent r mode = m := by
  unfold percent
  rw [hr]
  exact Money.divRound_exact m.amount (100 * 10 ^ r.exponent) mode
    (Nat.mul_pos (by decide) (Rate.ten_pow_pos r.exponent))

/-- 100% of any amount is that amount in both rounding modes. -/
theorem percent_100 (m : Money c) (mode : RoundingMode) :
    m.percent 100 mode = m :=
  percent_one_hundred m 100 mode (by decide)

/-- `Money.percent` is definitionally `Money.mulDiv` by `r.mantissa / (100 * 10 ^ r.exponent)`. -/
theorem percent_eq_mulDiv (m : Money c) (r : Rate) (mode : RoundingMode) :
    m.percent r mode =
      m.mulDiv r.mantissa (100 * 10 ^ r.exponent) mode
        (Nat.mul_pos (by decide) (Rate.ten_pow_pos r.exponent)) := rfl

end Money

end LeanCents
