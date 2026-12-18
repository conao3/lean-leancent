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
  let n := m.amount.natAbs
  let s := m.amount.sign
  (List.replicate (n % k) (n / k + 1) ++ List.replicate (k - n % k) (n / k)).map
    (fun (x : Nat) => ⟨s * (x : Int)⟩)

private theorem split_eq_splitInt (m : Money c) (k : Nat) (h : 0 < k) :
    m.split k h = (splitInt m.amount k).map Money.mk := by
  simp [split, splitInt, splitNat]

/-- Checked split: `none` when `k = 0`. -/
def split? (m : Money c) (k : Nat) : Option (List (Money c)) :=
  if h : 0 < k then some (m.split k h) else none

/-- **Conservation**: the parts of a split always add up to the original. -/
theorem total_split (m : Money c) (k : Nat) (h : 0 < k) : total (m.split k h) = m := by
  ext
  simp [total_amount, split_eq_splitInt, List.map_map, Function.comp_def, sum_splitInt _ _ h]

/-- **Count**: a split into `k` parts has exactly `k` parts. -/
theorem length_split (m : Money c) (k : Nat) (h : 0 < k) : (m.split k h).length = k := by
  simp [split_eq_splitInt, length_splitInt _ _ h]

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
  simp only [split_eq_splitInt, splitInt, neg_amount, Int.natAbs_neg, Int.sign_neg, List.map_map,
    Function.comp_def]
  congr 1
  funext x
  ext
  simp [Int.neg_mul]

private theorem sign_cases (a : Int) : a.sign = 1 ∨ a.sign = 0 ∨ a.sign = -1 := by
  rcases Int.lt_trichotomy a 0 with h | h | h
  · exact Or.inr (Or.inr (Int.sign_eq_neg_one_of_neg h))
  · subst h; exact Or.inr (Or.inl rfl)
  · exact Or.inl (Int.sign_eq_one_of_pos h)

private theorem natAbs_le_one (z : Int) (h1 : -1 ≤ z) (h2 : z ≤ 1) : z.natAbs ≤ 1 := by
  rcases Int.natAbs_eq z with h | h <;> omega

private theorem mem_splitNat {n k x : Nat} (hx : x ∈ splitNat n k) :
    x = n / k ∨ x = n / k + 1 := by
  simp only [splitNat, List.mem_append, List.mem_replicate] at hx
  omega

private theorem mem_split_amount {m : Money c} {k : Nat} {h : 0 < k} {p : Money c}
    (hp : p ∈ m.split k h) :
    ∃ x : Nat, (x = m.amount.natAbs / k ∨ x = m.amount.natAbs / k + 1) ∧
      p.amount = m.amount.sign * (x : Int) := by
  rw [split_eq_splitInt] at hp
  unfold splitInt at hp
  rw [List.map_map, List.mem_map] at hp
  obtain ⟨x, hx, rfl⟩ := hp
  exact ⟨x, mem_splitNat hx, rfl⟩

/-- **Fairness**: any two parts of a split differ by at most one minor unit. -/
theorem split_fair (m : Money c) (k : Nat) (h : 0 < k) :
    ∀ p ∈ m.split k h, ∀ q ∈ m.split k h, (p.amount - q.amount).natAbs ≤ 1 := by
  intro p hp q hq
  obtain ⟨x, hx, hpx⟩ := mem_split_amount hp
  obtain ⟨y, hy, hqy⟩ := mem_split_amount hq
  rw [hpx, hqy]
  rcases sign_cases m.amount with hs | hs | hs <;> rw [hs] <;> apply natAbs_le_one <;> omega

/-- **Non-negativity**: a non-negative amount splits into non-negative parts. -/
theorem split_nonneg (m : Money c) (k : Nat) (h : 0 < k) (ha : 0 ≤ m.amount) :
    ∀ p ∈ m.split k h, 0 ≤ p.amount := by
  intro p hp
  obtain ⟨x, -, hpx⟩ := mem_split_amount hp
  rw [hpx]
  rcases Int.lt_or_eq_of_le ha with h' | h'
  · rw [Int.sign_eq_one_of_pos h']; omega
  · rw [← h', Int.sign_zero]; omega

/-- **Order**: the first `|m| % k` parts get `|m| / k + 1` (with the sign of `m`), the rest
get `|m| / k`. -/
theorem split_eq_replicate_append (m : Money c) (k : Nat) (h : 0 < k) :
    m.split k h =
      List.replicate (m.amount.natAbs % k)
          (⟨m.amount.sign * ((m.amount.natAbs / k + 1 : Nat) : Int)⟩ : Money c) ++
        List.replicate (k - m.amount.natAbs % k)
          (⟨m.amount.sign * ((m.amount.natAbs / k : Nat) : Int)⟩ : Money c) := by
  simp only [split, List.map_append, List.map_replicate]

end Money

end LeanCents
