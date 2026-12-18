import LeanCents.Basic

/-!
# LeanCents.Allocate

Allocation of an amount by natural-number weights. For amount magnitude `N` and
total weight `W = ws.sum > 0`, each share is the difference between successive
cumulative ceilings, equivalently the difference between successive floors
`N * rem / W - N * (rem - w) / W` where `rem` tracks the remaining weight in
linear time. Earlier parts receive remainders first, a zero weight always gets
`0`, every share is strictly within one minor unit of its exact proportional
share, and a negative amount is allocated symmetrically.

`Money.total_allocate` proves that the parts always add up to the original
amount, `Money.length_allocate` that there is one part per weight,
`Money.allocate_quota` that every share satisfies `|p * W - m * w| < W`, and
`Money.total_take_allocate` pins the exact deterministic prefix sum for every `k`.

Note the intentional difference from `Money.split` (equal front-loaded splitting):
`(usd 2).allocate [1, 1, 1, 1] = [usd 1, usd 0, usd 1, usd 0]` (each prefix tracks
the cumulative proportion), whereas `(usd 2).split 4 = [usd 1, usd 1, usd 0, usd 0]`.
-/

namespace LeanCents

/-- Linear-time weighted allocation of magnitude `n` with total weight `totalW`,
tracking the remaining weight `rem` across `ws`. -/
private def allocGo (n totalW : Nat) : Nat → List Nat → List Nat
  | _, [] => []
  | rem, w :: ws =>
    let rem' := rem - w
    (n * rem / totalW - n * rem' / totalW) :: allocGo n totalW rem' ws

/-- Allocate `n` by weights `ws`, one part per weight.
Internal: callers go through `Money.allocate`, which demands `0 < ws.sum`. -/
private def allocNat (n : Nat) (ws : List Nat) : List Nat :=
  let totalW := ws.sum
  allocGo n totalW totalW ws

/-- Allocate an integer: allocate the magnitude, then reapply the sign. -/
private def allocInt (a : Int) (ws : List Nat) : List Int :=
  (allocNat a.natAbs ws).map (fun (x : Nat) => a.sign * (x : Int))

private theorem length_allocGo (n totalW rem : Nat) (ws : List Nat) :
    (allocGo n totalW rem ws).length = ws.length := by
  induction ws generalizing rem with
  | nil => rfl
  | cons w ws ih => simp [allocGo, ih]

private theorem sum_allocGo (n totalW : Nat) (ws : List Nat) :
    (allocGo n totalW ws.sum ws).sum = n * ws.sum / totalW := by
  induction ws with
  | nil => simp [allocGo]
  | cons w ws ih =>
    simp only [allocGo, List.sum_cons]
    have hsub : w + ws.sum - w = ws.sum := Nat.add_sub_cancel_left w ws.sum
    rw [hsub, ih]
    have hle : n * ws.sum / totalW ≤ n * (w + ws.sum) / totalW :=
      Nat.div_le_div_right (Nat.mul_le_mul_left n (Nat.le_add_left ws.sum w))
    omega

private theorem sum_drop_le (ws : List Nat) (k : Nat) : (ws.drop k).sum ≤ ws.sum := by
  have h : ws = ws.take k ++ ws.drop k := (List.take_append_drop k ws).symm
  conv => rhs; rw [h]
  rw [List.sum_append]
  exact Nat.le_add_left _ _

private theorem sum_take_allocGo (n totalW : Nat) (ws : List Nat) (k : Nat) :
    ((allocGo n totalW ws.sum ws).take k).sum =
      n * ws.sum / totalW - n * (ws.drop k).sum / totalW := by
  induction ws generalizing k with
  | nil => simp [allocGo]
  | cons w ws ih =>
    cases k with
    | zero => simp [allocGo]
    | succ k =>
      simp only [allocGo, List.sum_cons, List.take_succ_cons, List.drop_succ_cons]
      have hsub : w + ws.sum - w = ws.sum := Nat.add_sub_cancel_left w ws.sum
      rw [hsub, ih k]
      have h1 : (ws.drop k).sum ≤ ws.sum := sum_drop_le ws k
      have h2 : n * (ws.drop k).sum / totalW ≤ n * ws.sum / totalW :=
        Nat.div_le_div_right (Nat.mul_le_mul_left n h1)
      have h3 : n * ws.sum / totalW ≤ n * (w + ws.sum) / totalW :=
        Nat.div_le_div_right (Nat.mul_le_mul_left n (Nat.le_add_left ws.sum w))
      omega

private theorem sum_take_allocNat (n : Nat) (ws : List Nat) (h : 0 < ws.sum) (k : Nat) :
    ((allocNat n ws).take k).sum = n - n * (ws.drop k).sum / ws.sum := by
  rw [allocNat, sum_take_allocGo, Nat.mul_div_cancel n h]

private theorem sum_allocNat (n : Nat) (ws : List Nat) (h : 0 < ws.sum) :
    (allocNat n ws).sum = n := by
  rw [allocNat, sum_allocGo, Nat.mul_div_cancel n h]

private theorem length_allocNat (n : Nat) (ws : List Nat) :
    (allocNat n ws).length = ws.length :=
  length_allocGo n ws.sum ws.sum ws

private theorem sum_map_sign_mul (s : Int) (l : List Nat) :
    (l.map (fun (x : Nat) => s * (x : Int))).sum = s * (l.sum : Int) := by
  induction l with
  | nil => simp
  | cons x xs ih => simp [ih, Int.mul_add]

private theorem sum_allocInt (a : Int) (ws : List Nat) (h : 0 < ws.sum) :
    (allocInt a ws).sum = a := by
  rw [allocInt, sum_map_sign_mul, sum_allocNat _ _ h]
  exact Int.sign_mul_natAbs a

private theorem natAbs_lt_of_bounds (z : Int) (W : Nat) (h1 : -(W : Int) < z) (h2 : z < W) :
    z.natAbs < W := by
  rcases Int.natAbs_eq z with h | h <;> omega

private theorem share_quota (n totalW rem w : Nat) (hW : 0 < totalW) (hw : w ≤ rem) :
    (((n * rem / totalW - n * (rem - w) / totalW : Nat) : Int) * (totalW : Int) -
      (n : Int) * (w : Int)).natAbs < totalW := by
  have hab : n * rem = n * (rem - w) + n * w := by
    rw [← Nat.mul_add, Nat.sub_add_cancel hw]
  have hq : n * (rem - w) / totalW ≤ n * rem / totalW :=
    Nat.div_le_div_right (Nat.mul_le_mul_left n (Nat.sub_le rem w))
  have hda := Nat.div_add_mod (n * rem) totalW
  have hdb := Nat.div_add_mod (n * (rem - w)) totalW
  have hma := Nat.mod_lt (n * rem) hW
  have hmb := Nat.mod_lt (n * (rem - w)) hW
  have hcast : ((n * rem / totalW - n * (rem - w) / totalW : Nat) : Int) =
      ((n * rem / totalW : Nat) : Int) - ((n * (rem - w) / totalW : Nat) : Int) :=
    Int.ofNat_sub hq
  rw [hcast, Int.sub_mul]
  have heq : ((n * rem / totalW : Nat) : Int) * (totalW : Int) -
      ((n * (rem - w) / totalW : Nat) : Int) * (totalW : Int) - (n : Int) * (w : Int) =
      ((n * (rem - w) % totalW : Nat) : Int) - ((n * rem % totalW : Nat) : Int) := by
    have ha' : (totalW : Int) * ((n * rem / totalW : Nat) : Int) + ((n * rem % totalW : Nat) : Int) =
        (n : Int) * (rem : Int) := by exact_mod_cast hda
    have hb' : (totalW : Int) * ((n * (rem - w) / totalW : Nat) : Int) + ((n * (rem - w) % totalW : Nat) : Int) =
        (n : Int) * ((rem - w : Nat) : Int) := by exact_mod_cast hdb
    have hab' : (n : Int) * (rem : Int) = (n : Int) * ((rem - w : Nat) : Int) + (n : Int) * (w : Int) := by
      exact_mod_cast hab
    rw [Int.mul_comm ((n * rem / totalW : Nat) : Int), Int.mul_comm ((n * (rem - w) / totalW : Nat) : Int)]
    omega
  rw [heq]
  apply natAbs_lt_of_bounds <;> omega

private theorem allocGo_quota (n totalW : Nat) (hW : 0 < totalW) (ws : List Nat) :
    ∀ wp ∈ ws.zip (allocGo n totalW ws.sum ws),
      ((wp.2 : Int) * (totalW : Int) - (n : Int) * (wp.1 : Int)).natAbs < totalW := by
  induction ws with
  | nil => intro wp h; cases h
  | cons w ws ih =>
    intro wp hmem
    simp only [allocGo, List.sum_cons, List.zip_cons_cons, List.mem_cons] at hmem
    have hsub : w + ws.sum - w = ws.sum := Nat.add_sub_cancel_left w ws.sum
    rcases hmem with rfl | htail
    · exact share_quota n totalW (w + ws.sum) w hW (Nat.le_add_right w ws.sum)
    · rw [hsub] at htail
      exact ih wp htail

private theorem allocGo_zero_weight (n totalW rem : Nat) (ws : List Nat) :
    ∀ wp ∈ ws.zip (allocGo n totalW rem ws), wp.1 = 0 → wp.2 = 0 := by
  induction ws generalizing rem with
  | nil => intro wp h; cases h
  | cons w ws ih =>
    intro wp hmem hw
    simp only [allocGo, List.zip_cons_cons, List.mem_cons] at hmem
    rcases hmem with rfl | htail
    · simp only at hw
      subst hw
      simp
    · exact ih (rem - w) wp htail hw

namespace Money

variable {c : Currency}

private theorem foldl_add_eq_sum (ws : List Nat) (init : Nat) :
    ws.foldl (· + ·) init = init + ws.sum := by
  induction ws generalizing init with
  | nil => simp
  | cons w ws ih => simp [ih, Nat.add_assoc]

/-- Allocate `m` by natural-number weights, one part per weight. The proof
`0 < ws.sum` rejects an empty or all-zero weight list; for literal weights it
is found automatically (`(usd 10000).allocate [50, 30, 20]`). -/
def allocate (m : Money c) (ws : List Nat) (_h : 0 < ws.sum := by decide) : List (Money c) :=
  let n := m.amount.natAbs
  let totalW := ws.foldl (· + ·) 0
  let s := m.amount.sign
  (ws.foldl (fun (acc : Nat × List (Money c)) w =>
    let rem' := acc.1 - w
    let share := n * acc.1 / totalW - n * rem' / totalW
    (rem', ⟨s * (share : Int)⟩ :: acc.2)) (totalW, [])).2.reverse

private theorem foldl_alloc_eq (n totalW : Nat) (s : Int) (rem : Nat) (acc : List (Money c))
    (ws : List Nat) :
    (ws.foldl (fun (st : Nat × List (Money c)) w =>
      let rem' := st.1 - w
      let share := n * st.1 / totalW - n * rem' / totalW
      (rem', (⟨s * (share : Int)⟩ : Money c) :: st.2)) (rem, acc)).2.reverse =
    acc.reverse ++ (allocGo n totalW rem ws).map (fun x => ⟨s * (x : Int)⟩) := by
  induction ws generalizing rem acc with
  | nil => simp [allocGo]
  | cons w ws ih =>
    simp only [List.foldl_cons, allocGo, List.map_cons]
    rw [ih]
    simp [List.reverse_cons, List.append_assoc]

private theorem allocate_eq_allocInt (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    m.allocate ws h = (allocInt m.amount ws).map Money.mk := by
  unfold allocate allocInt allocNat
  simp only [foldl_add_eq_sum, Nat.zero_add]
  rw [foldl_alloc_eq, List.reverse_nil, List.nil_append, List.map_map]
  rfl

/-- Checked allocation: `none` when the weights are empty or all zero.
Sums `ws` once in a stack-safe pass before folding shares. -/
def allocate? (m : Money c) (ws : List Nat) : Option (List (Money c)) :=
  let totalW := ws.foldl (· + ·) 0
  if totalW = 0 then
    none
  else
    let n := m.amount.natAbs
    let s := m.amount.sign
    some (ws.foldl (fun (acc : Nat × List (Money c)) w =>
      let rem' := acc.1 - w
      let share := n * acc.1 / totalW - n * rem' / totalW
      (rem', ⟨s * (share : Int)⟩ :: acc.2)) (totalW, [])).2.reverse

theorem allocate?_nil (m : Money c) : m.allocate? [] = none := rfl

theorem allocate?_zero_sum (m : Money c) (ws : List Nat) (h : ws.sum = 0) :
    m.allocate? ws = none := by
  simp [allocate?, foldl_add_eq_sum, h]

theorem allocate?_pos (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    m.allocate? ws = some (m.allocate ws h) := by
  have hne : ws.foldl (· + ·) 0 ≠ 0 := by
    rw [foldl_add_eq_sum, Nat.zero_add]
    omega
  simp [allocate?, allocate, hne]

/-- **Conservation**: the parts of an allocation always add up to the original. -/
theorem total_allocate (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    total (m.allocate ws h) = m := by
  ext
  simp [total_amount, allocate_eq_allocInt, List.map_map, Function.comp_def, sum_allocInt _ _ h]

/-- **Count**: an allocation has one part per weight. -/
theorem length_allocate (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    (m.allocate ws h).length = ws.length := by
  simp [allocate_eq_allocInt, allocInt, length_allocNat]

/-- A checked allocation that succeeds keeps the total and has one part per weight. -/
theorem allocate?_spec (m : Money c) (ws : List Nat) (xs : List (Money c))
    (hx : m.allocate? ws = some xs) : total xs = m ∧ xs.length = ws.length := by
  by_cases h : 0 < ws.sum
  · rw [allocate?_pos m ws h] at hx
    cases hx
    exact ⟨total_allocate m ws h, length_allocate m ws h⟩
  · have hz : ws.sum = 0 := by omega
    rw [allocate?_zero_sum m ws hz] at hx
    cases hx

/-- **Symmetry**: allocating `-m` negates every part of allocating `m`. -/
theorem allocate_neg (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    (-m).allocate ws h = (m.allocate ws h).map (fun p => -p) := by
  simp only [allocate_eq_allocInt, allocInt, neg_amount, Int.natAbs_neg, Int.sign_neg, List.map_map,
    Function.comp_def]
  congr 1
  funext x
  ext
  simp [Int.neg_mul]

/-- **Non-negativity**: a non-negative amount allocates into non-negative parts. -/
theorem allocate_nonneg (m : Money c) (ws : List Nat) (h : 0 < ws.sum) (ha : 0 ≤ m.amount) :
    ∀ p ∈ m.allocate ws h, 0 ≤ p.amount := by
  intro p hp
  rw [allocate_eq_allocInt] at hp
  unfold allocInt at hp
  rw [List.map_map, List.mem_map] at hp
  obtain ⟨x, -, rfl⟩ := hp
  show 0 ≤ m.amount.sign * (x : Int)
  rcases Int.lt_or_eq_of_le ha with h' | h'
  · rw [Int.sign_eq_one_of_pos h']; omega
  · rw [← h', Int.sign_zero]; omega

private theorem mem_zip_map_right {α β γ : Type} (f : β → γ) {xs : List α} {ys : List β}
    {a : α} {g : γ} (h : (a, g) ∈ xs.zip (ys.map f)) :
    ∃ b, (a, b) ∈ xs.zip ys ∧ f b = g := by
  induction xs generalizing ys with
  | nil => cases h
  | cons x xs ih =>
    cases ys with
    | nil => cases h
    | cons y ys =>
      simp only [List.map_cons, List.zip_cons_cons, List.mem_cons] at h
      rcases h with h1 | h2
      · cases h1
        exact ⟨y, List.Mem.head _, rfl⟩
      · obtain ⟨b, hb, rfl⟩ := ih h2
        exact ⟨b, List.Mem.tail _ hb, rfl⟩

/-- **Quota**: every share is strictly within one minor unit of its exact
proportional share (`|p * W - m * w| < W`). -/
theorem allocate_quota (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    ∀ wp ∈ ws.zip (m.allocate ws h),
      (wp.2.amount * (ws.sum : Int) - m.amount * (wp.1 : Int)).natAbs < ws.sum := by
  intro ⟨w, p⟩ hmem
  rw [allocate_eq_allocInt] at hmem
  unfold allocInt at hmem
  rw [List.map_map] at hmem
  obtain ⟨x, hx, hp⟩ := mem_zip_map_right _ hmem
  have hq := allocGo_quota m.amount.natAbs ws.sum h ws (w, x) hx
  have hp_amt : p.amount = m.amount.sign * (x : Int) := by
    rw [← hp]; rfl
  rw [hp_amt]
  have hsign_m : m.amount = m.amount.sign * (m.amount.natAbs : Int) :=
    (Int.sign_mul_natAbs m.amount).symm
  have hfac : m.amount.sign * (x : Int) * (ws.sum : Int) - m.amount * (w : Int) =
      m.amount.sign * ((x : Int) * (ws.sum : Int) - (m.amount.natAbs : Int) * (w : Int)) := by
    conv => lhs; rhs; rw [hsign_m]
    rw [Int.mul_assoc, Int.mul_assoc, ← Int.mul_sub]
  rw [hfac, Int.natAbs_mul]
  rcases Int.lt_trichotomy m.amount 0 with hm | hm | hm
  · rw [Int.sign_eq_neg_one_of_neg hm]; simp [hq]
  · rw [hm, Int.sign_zero]; simpa using h
  · rw [Int.sign_eq_one_of_pos hm]; simp [hq]

/-- **Zero weight**: a zero weight always receives zero. -/
theorem allocate_zero_weight (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    ∀ wp ∈ ws.zip (m.allocate ws h), wp.1 = 0 → wp.2 = 0 := by
  intro ⟨w, p⟩ hmem hw
  rw [allocate_eq_allocInt] at hmem
  unfold allocInt at hmem
  rw [List.map_map] at hmem
  obtain ⟨x, hx, hp⟩ := mem_zip_map_right _ hmem
  have hx0 : x = 0 := allocGo_zero_weight m.amount.natAbs ws.sum ws.sum ws (w, x) hx hw
  rw [← hp, hx0]
  ext
  simp

/-- **Prefix order**: for every `k : Nat` (including `k = 0`, `k ≥ ws.length`, negative amounts,
and zero weights), the first `k` shares of `m.allocate ws h` sum to
`sign(m) * (|m| - ⌊|m| * (ws.drop k).sum / ws.sum⌋)`.

This pins the deterministic share order of weighted allocation (for example,
`(usd 2).allocate [1, 1, 1, 1] = [usd 1, usd 0, usd 1, usd 0]`, whereas
`(usd 2).split 4 = [usd 1, usd 1, usd 0, usd 0]`). -/
theorem total_take_allocate (m : Money c) (ws : List Nat) (h : 0 < ws.sum) (k : Nat) :
    (total ((m.allocate ws h).take k)).amount =
      m.amount.sign * ((m.amount.natAbs - m.amount.natAbs * (ws.drop k).sum / ws.sum : Nat) : Int) := by
  rw [total_amount, allocate_eq_allocInt, allocInt, List.map_map, ← List.map_take, List.map_map]
  simp only [Function.comp_def]
  rw [sum_map_sign_mul, sum_take_allocNat m.amount.natAbs ws h k]

end Money

end LeanCents
