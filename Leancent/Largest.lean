import Leancent.Split

namespace Leancent.Money

variable {c : Currency}

private def floors (n d : Nat) (ws : List Nat) :=
  (ws.map (fun w => n * w / d)).sum

private def residues (n d : Nat) (ws : List Nat) :=
  (ws.map (fun w => n * w % d)).filter (· != 0)

private def winners (n d : Nat) (ws : List Nat) :=
  ((residues n d ws).mergeSort (· ≥ ·)).take (n - floors n d ws)

/-- Consume one winning residue per bonus, breaking ties in input order. -/
private def distribute (n d : Nat) : List Nat → List Nat → List Nat
  | [], _ => []
  | w :: ws, rs =>
    let r := n * w % d
    (n * w / d + if r ∈ rs then 1 else 0) :: distribute n d ws (rs.erase r)

/-- Hamilton allocation in input order. Rank fractional parts of the magnitude
from largest to smallest, then restore the sign of the amount. -/
def allocateLargest (m : Money c) (ws : List Nat) (_h : 0 < ws.sum := by decide) :
    List (Money c) :=
  let n := m.amount.natAbs
  (distribute n ws.sum ws (winners n ws.sum ws)).map (fun (x : Nat) => ⟨m.amount.sign * x⟩)

def allocateLargest? (m : Money c) (ws : List Nat) : Option (List (Money c)) :=
  if h : 0 < ws.sum then some (m.allocateLargest ws h) else none

private theorem bounds (n d : Nat) (hd : 0 < d) (ws : List Nat) :
    floors n d ws * d ≤ n * ws.sum ∧
    n * ws.sum ≤ (floors n d ws + (residues n d ws).length) * d := by
  induction ws with
  | nil => simp [floors, residues]
  | cons w ws ih =>
    have he := Nat.div_add_mod (n * w) d
    rw [Nat.mul_comm d] at he
    have hm := Nat.mod_lt (n * w) hd
    simp only [floors, residues, Nat.add_mul] at *
    rw [List.sum_cons, Nat.mul_add]
    by_cases h : n * w % d = 0 <;>
      simp [h, Nat.add_mul] <;> omega

private theorem winners_length (n : Nat) (ws : List Nat) (h : 0 < ws.sum) :
    floors n ws.sum ws + (winners n ws.sum ws).length = n := by
  obtain ⟨lo, hi⟩ := bounds n ws.sum h ws
  have := Nat.le_of_mul_le_mul_right lo h
  have := Nat.le_of_mul_le_mul_right hi h
  simp only [winners, List.length_take, List.length_mergeSort]
  omega

private theorem distribute_sum (n d : Nat) (ws rs : List Nat)
    (h : ∀ r, rs.count r ≤ (ws.map (fun w => n * w % d)).count r) :
    (distribute n d ws rs).sum = floors n d ws + rs.length := by
  induction ws generalizing rs with
  | nil =>
    cases rs with
    | nil => rfl
    | cons r rs => simpa using h r
  | cons w ws ih =>
    have ht : ∀ r, (rs.erase (n * w % d)).count r ≤
        (ws.map (fun x => n * x % d)).count r := by
      intro r
      specialize h r
      rw [List.map_cons] at h
      by_cases e : r = n * w % d
      · subst r
        rw [List.count_cons_self] at h
        rw [List.count_erase_self]
        omega
      · rw [List.count_erase_of_ne e]
        rwa [List.count_cons_of_ne (Ne.symm e)] at h
    simp only [distribute, List.sum_cons, ih _ ht, floors, List.map_cons]
    by_cases hr : n * w % d ∈ rs
    · have := List.length_pos_of_mem hr
      rw [ite_eq_left hr, List.length_erase_of_mem hr]
      omega
    · rw [ite_eq_right hr, List.erase_of_not_mem hr]
      omega

private theorem signed_sum (s : Int) (xs : List Nat) :
    (xs.map (fun (x : Nat) => s * (x : Int))).sum = s * (xs.sum : Int) := by
  induction xs with
  | nil => simp
  | cons x xs ih => simp [ih, Int.mul_add]

theorem total_allocateLargest (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    total (m.allocateLargest ws h) = m := by
  apply Money.ext
  simp only [total_amount, allocateLargest, List.map_map, Function.comp_def]
  rw [signed_sum, distribute_sum, winners_length _ _ h, Int.sign_mul_natAbs]
  intro r
  unfold winners
  apply Nat.le_trans ((List.take_sublist _ _).count_le r)
  rw [(List.mergeSort_perm _ _).count_eq r]
  exact (List.filter_sublist).count_le r

private theorem quota (a : Int) (d w x : Nat) (hd : 0 < d)
    (hx : x = a.natAbs * w / d ∨
      (x = a.natAbs * w / d + 1 ∧ a.natAbs * w % d ≠ 0)) :
    (a.sign * (x : Int) * d - a * w).natAbs < d := by
  have he := Nat.div_add_mod (a.natAbs * w) d
  rw [Nat.mul_comm d] at he
  have hm := Nat.mod_lt (a.natAbs * w) hd
  have hq : ((x : Int) * d - (a.natAbs : Int) * w).natAbs < d := by
    rcases hx with rfl | ⟨rfl, _⟩ <;>
      simp only [← Int.natCast_mul, Nat.add_mul, Nat.one_mul] <;> omega
  conv => lhs; arg 1; rhs; lhs; rw [← Int.sign_mul_natAbs a]
  rw [Int.mul_assoc, Int.mul_assoc, ← Int.mul_sub, Int.natAbs_mul]
  rcases Int.lt_trichotomy a 0 with h | h | h
  · rw [Int.sign_eq_neg_one_of_neg h]; simp [hq]
  · rw [h, Int.sign_zero]; simpa using hd
  · rw [Int.sign_eq_one_of_pos h]; simp [hq]

/-- Every equal share differs from the exact quotient by less than one unit. -/
theorem split_quota (m : Money c) (k : Nat) (h : 0 < k) :
    ∀ p ∈ m.split k h, (p.amount * k - m.amount).natAbs < k := by
  rw [split_eq_replicate_append]
  intro p hp
  simp only [List.mem_append, List.mem_replicate] at hp
  rcases hp with ⟨hr, rfl⟩ | ⟨_, rfl⟩
  · simpa using quota m.amount k 1 (m.amount.natAbs / k + 1) h (by simp [hr])
  · simpa using quota m.amount k 1 (m.amount.natAbs / k) h (by simp)

private theorem distribute_quota (m : Money c) (d : Nat) (hd : 0 < d) (ws rs : List Nat)
    (hz : 0 ∉ rs) :
    ∀ wp ∈ ws.zip ((distribute m.amount.natAbs d ws rs).map
      (fun (x : Nat) => (⟨m.amount.sign * x⟩ : Money c))),
      (wp.2.amount * d - m.amount * wp.1).natAbs < d := by
  induction ws generalizing rs with
  | nil => simp
  | cons w ws ih =>
    intro wp hp
    simp only [distribute, List.map_cons, List.zip_cons_cons, List.mem_cons] at hp
    rcases hp with rfl | ht
    · apply quota _ _ _ _ hd
      split
      · rename_i hr
        exact .inr ⟨rfl, fun e => hz (e ▸ hr)⟩
      · exact .inl rfl
    · exact ih _ (fun h => hz (List.mem_of_mem_erase h)) wp ht

/-- Strict proportional error bound, scaled by the total weight. -/
theorem allocateLargest_quota (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    ∀ wp ∈ ws.zip (m.allocateLargest ws h),
      (wp.2.amount * ws.sum - m.amount * wp.1).natAbs < ws.sum := by
  apply distribute_quota _ _ h
  intro hz
  have hm := (List.mergeSort_perm _ _).mem_iff.mp (List.mem_of_mem_take hz)
  simp [residues] at hm

private theorem distribute_length (n d : Nat) (ws rs : List Nat) :
    (distribute n d ws rs).length = ws.length := by
  induction ws generalizing rs with
  | nil => rfl
  | cons w ws ih => simp [distribute, ih]

theorem length_allocateLargest (m : Money c) (ws : List Nat) (h : 0 < ws.sum) :
    (m.allocateLargest ws h).length = ws.length := by
  simp [allocateLargest, distribute_length]

theorem allocateLargest?_spec (m : Money c) (ws : List Nat) (xs : List (Money c))
    (hx : m.allocateLargest? ws = some xs) :
    total xs = m ∧ xs.length = ws.length ∧
      ∀ wp ∈ ws.zip xs, (wp.2.amount * ws.sum - m.amount * wp.1).natAbs < ws.sum := by
  unfold allocateLargest? at hx
  split at hx
  · rename_i h
    cases hx
    exact ⟨total_allocateLargest m ws h, length_allocateLargest m ws h,
      allocateLargest_quota m ws h⟩
  · contradiction

end Leancent.Money
