import LeanCents.Basic

/-!
# LeanCents.Split

Even allocation of an amount among `k > 0` parts. Each part gets the
quotient; the remainder is handed out one minor unit at a time starting from
the first part. A negative amount is split symmetrically
(`(-m).split k = (m.split k).map (-·)`).

The theorems `Money.total_split` and `Money.length_split` prove that the parts
always add up to the original amount and that there are exactly `k` of them.
-/

namespace LeanCents

/-- Split a natural number `n` into `k` parts, larger parts first.
Internal: callers go through `Money.split`, which demands `0 < k`. -/
private def splitNat (n k : Nat) : List Nat :=
  List.replicate (n % k) (n / k + 1) ++ List.replicate (k - n % k) (n / k)

/-- Split an integer into `k` parts: split the magnitude, then reapply the sign. -/
private def splitInt (a : Int) (k : Nat) : List Int :=
  (splitNat a.natAbs k).map (fun (x : Nat) => a.sign * (x : Int))

private theorem sum_replicate_nat (n a : Nat) : (List.replicate n a).sum = n * a := by
  induction n with
  | zero => simp
  | succ n ih => simp [List.replicate_succ, ih, Nat.succ_mul, Nat.add_comm]

private theorem length_splitNat (n k : Nat) (hk : 0 < k) : (splitNat n k).length = k := by
  have : n % k < k := Nat.mod_lt _ hk
  simp [splitNat]; omega

private theorem sum_splitNat (n k : Nat) (hk : 0 < k) : (splitNat n k).sum = n := by
  have hlt : n % k < k := Nat.mod_lt _ hk
  have hdm := Nat.mod_add_div n k
  simp only [splitNat, List.sum_append, sum_replicate_nat]
  -- r * (q + 1) + (k - r) * q = k * q + r = n
  generalize n % k = r at *
  generalize n / k = q at *
  have hk' : k = r + (k - r) := by omega
  rw [Nat.mul_succ]
  conv => rhs; rw [← hdm, hk', Nat.add_mul]
  omega

private theorem sum_map_mul_natCast (s : Int) (l : List Nat) :
    (l.map (fun (x : Nat) => s * (x : Int))).sum = s * (l.sum : Int) := by
  induction l with
  | nil => simp
  | cons x xs ih => simp [ih, Int.mul_add]

private theorem length_splitInt (a : Int) (k : Nat) (hk : 0 < k) :
    (splitInt a k).length = k := by
  simp [splitInt, length_splitNat _ _ hk]

private theorem sum_splitInt (a : Int) (k : Nat) (hk : 0 < k) : (splitInt a k).sum = a := by
  simp only [splitInt, sum_map_mul_natCast, sum_splitNat _ _ hk]
  exact Int.sign_mul_natAbs a

namespace Money

variable {c : Currency}

/-- Split `m` into `k > 0` parts as evenly as possible; the remainder goes to
the first parts. The proof `0 < k` makes a zero-way split impossible; for a
literal `k` it is found automatically (`(usd 10000).split 3`). -/
def split (m : Money c) (k : Nat) (_h : 0 < k := by decide) : List (Money c) :=
  (splitInt m.amount k).map Money.mk

/-- Checked split: `none` when `k = 0`. -/
def split? (m : Money c) (k : Nat) : Option (List (Money c)) :=
  if h : 0 < k then some (m.split k h) else none

/-- **Conservation**: the parts of a split always add up to the original. -/
theorem total_split (m : Money c) (k : Nat) (h : 0 < k) : total (m.split k h) = m := by
  ext
  simp [total, split, List.map_map, Function.comp_def, sum_splitInt _ _ h]

/-- **Count**: a split into `k` parts has exactly `k` parts. -/
theorem length_split (m : Money c) (k : Nat) (h : 0 < k) : (m.split k h).length = k := by
  simp [split, length_splitInt _ _ h]

theorem split?_zero (m : Money c) : m.split? 0 = none := rfl

theorem split?_pos (m : Money c) (k : Nat) (h : 0 < k) : m.split? k = some (m.split k h) := by
  simp [split?, h]

/-- Checked split: whenever it succeeds the parts sum to `m` and there are `k`. -/
theorem split?_spec (m : Money c) (k : Nat) (ps : List (Money c))
    (hs : m.split? k = some ps) : total ps = m ∧ ps.length = k := by
  unfold split? at hs
  split at hs
  · rename_i h
    cases hs
    exact ⟨total_split m k h, length_split m k h⟩
  · cases hs

/-- **Symmetry**: splitting `-m` negates every part of splitting `m`
(for every amount, zero included). -/
theorem split_neg (m : Money c) (k : Nat) (h : 0 < k) :
    (-m).split k h = (m.split k h).map (fun p => -p) := by
  simp only [split, splitInt, neg_amount, Int.natAbs_neg, Int.sign_neg, List.map_map,
    Function.comp_def]
  congr 1
  funext x
  ext
  simp [Int.neg_mul]

end Money

end LeanCents
