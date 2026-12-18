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

end Money

end LeanCents
