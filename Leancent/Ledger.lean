import Leancent.Basic

namespace Leancent

/-- A signed change to one named account. -/
structure Posting (c : Currency) where
  account : String
  delta : Money c
  deriving DecidableEq, Repr

/-- Only balanced batches can enter a ledger. -/
structure Transaction (c : Currency) where
  postings : List (Posting c)
  balanced : Money.total (postings.map Posting.delta) = 0

variable {c : Currency}

def Transaction.check? (ps : List (Posting c)) : Option (Transaction c) :=
  if h : Money.total (ps.map Posting.delta) = 0 then some ⟨ps, h⟩ else none

def Transaction.transfer (src dst : String) (m : Money c) : Transaction c :=
  ⟨[⟨src, -m⟩, ⟨dst, m⟩], by apply Money.ext; simp; omega⟩

/-- Immutable journal, most recent transaction first. -/
structure Ledger (c : Currency) where
  transactions : List (Transaction c) := []

namespace Ledger

def post (l : Ledger c) (t : Transaction c) : Ledger c :=
  ⟨t :: l.transactions⟩

private def credit (p : Posting c) : List (Posting c) → List (Posting c)
  | [] => [p]
  | b :: bs =>
    if b.account = p.account then { b with delta := b.delta + p.delta } :: bs
    else b :: credit p bs

/-- Combine repeated accounts into one row each, including zero balances. -/
def balances (l : Ledger c) : List (Posting c) :=
  l.transactions.foldl (fun bs t => t.postings.foldl (fun acc p => credit p acc) bs) []

def balance (l : Ledger c) (account : String) : Money c :=
  ((l.balances.find? (·.account == account)).map Posting.delta).getD 0

def net (l : Ledger c) : Money c :=
  Money.total (l.balances.map Posting.delta)

private def sum (bs : List (Posting c)) : Int :=
  (bs.map (fun b => b.delta.amount)).sum

private theorem sum_credit (p : Posting c) (bs : List (Posting c)) :
    sum (credit p bs) = sum bs + p.delta.amount := by
  induction bs with
  | nil => simp [credit, sum]
  | cons b bs ih =>
    unfold sum at *
    rw [credit]
    split <;> simp <;> omega

private theorem sum_batch (ps bs : List (Posting c)) :
    sum (ps.foldl (fun acc p => credit p acc) bs) = sum bs + sum ps := by
  induction ps generalizing bs with
  | nil => simp [sum]
  | cons p ps ih =>
    rw [List.foldl_cons, ih, sum_credit]
    simp [sum, Int.add_assoc]

private theorem sum_journal (ts : List (Transaction c)) (bs : List (Posting c)) :
    sum (ts.foldl (fun acc t => t.postings.foldl (fun a p => credit p a) acc) bs) = sum bs := by
  induction ts generalizing bs with
  | nil => rfl
  | cons t ts ih =>
    have h := congrArg Money.amount t.balanced
    simp [Function.comp_def] at h
    rw [List.foldl_cons, ih, sum_batch]
    simp [sum, h]

/-- The sum of the actual account balances is zero for every journal. -/
@[simp] theorem net_zero (l : Ledger c) : l.net = 0 := by
  apply Money.ext
  simp only [net, Money.total_amount, List.map_map, Money.zero_amount]
  exact sum_journal l.transactions []

theorem net_post (l : Ledger c) (t : Transaction c) : (l.post t).net = l.net := by
  simp

end Ledger
end Leancent
