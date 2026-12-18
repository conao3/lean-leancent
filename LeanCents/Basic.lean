/-!
# LeanCents.Basic

Currencies and the `Money` type. An amount is a signed integer number of
minor units (cents for USD, yen for JPY). The currency is part of the type,
so amounts in different currencies cannot be mixed by accident.
-/

namespace LeanCents

/-- Supported currencies. -/
inductive Currency where
  | USD
  | JPY
  deriving DecidableEq, Repr, Inhabited

namespace Currency

/-- ISO 4217 code. -/
def code : Currency → String
  | USD => "USD"
  | JPY => "JPY"

/-- Number of decimal digits of the minor unit. -/
def decimals : Currency → Nat
  | USD => 2
  | JPY => 0

end Currency

/-- A signed amount of money in the minor unit of currency `c`. -/
structure Money (c : Currency) where
  /-- Amount in minor units (cents, yen, ...). -/
  amount : Int
  deriving DecidableEq, Repr, Inhabited

namespace Money

variable {c : Currency}

@[ext] theorem ext {a b : Money c} (h : a.amount = b.amount) : a = b := by
  cases a; cases b; simp_all

/-- The zero amount. -/
def zero : Money c := ⟨0⟩

instance : Zero (Money c) := ⟨zero⟩
instance : Add (Money c) := ⟨fun a b => ⟨a.amount + b.amount⟩⟩
instance : Sub (Money c) := ⟨fun a b => ⟨a.amount - b.amount⟩⟩
instance : Neg (Money c) := ⟨fun a => ⟨-a.amount⟩⟩
instance : LE (Money c) := ⟨fun a b => a.amount ≤ b.amount⟩
instance : LT (Money c) := ⟨fun a b => a.amount < b.amount⟩
instance (a b : Money c) : Decidable (a ≤ b) := inferInstanceAs (Decidable (a.amount ≤ b.amount))
instance (a b : Money c) : Decidable (a < b) := inferInstanceAs (Decidable (a.amount < b.amount))

@[simp] theorem zero_amount : (0 : Money c).amount = 0 := rfl
@[simp] theorem add_amount (a b : Money c) : (a + b).amount = a.amount + b.amount := rfl
@[simp] theorem sub_amount (a b : Money c) : (a - b).amount = a.amount - b.amount := rfl
@[simp] theorem neg_amount (a : Money c) : (-a).amount = -a.amount := rfl

private theorem foldl_add_amount (xs : List (Money c)) (init : Int) :
    xs.foldl (fun acc m => acc + m.amount) init = init + (xs.map Money.amount).sum := by
  induction xs generalizing init with
  | nil => simp
  | cons x xs ih =>
    simp only [List.foldl_cons, List.map_cons, List.sum_cons, ih, Int.add_assoc]

/-- Sum of a list of amounts in the same currency, computed in one stack-safe pass. -/
def total (xs : List (Money c)) : Money c :=
  ⟨xs.foldl (fun acc m => acc + m.amount) 0⟩

/-- `Money.total` equals the mathematical sum of the amounts. -/
@[simp] theorem total_amount (xs : List (Money c)) :
    (total xs).amount = (xs.map Money.amount).sum := by
  simp [total, foldl_add_amount]

/-- Render as e.g. `USD 12.34`, `USD -0.05`, `JPY 500`. -/
def format (m : Money c) : String :=
  let d := c.decimals
  let n := m.amount.natAbs
  let sign := if m.amount < 0 then "-" else ""
  if d = 0 then
    s!"{c.code} {sign}{n}"
  else
    let base := 10 ^ d
    let frac := toString (n % base)
    let pad := String.ofList (List.replicate (d - frac.length) '0')
    s!"{c.code} {sign}{n / base}.{pad}{frac}"

instance : ToString (Money c) := ⟨format⟩

end Money

/-- `usd 1234` is USD 12.34 (the argument is in cents). -/
def usd (cents : Int) : Money .USD := ⟨cents⟩

/-- `jpy 500` is JPY 500 (the argument is in yen). -/
def jpy (yen : Int) : Money .JPY := ⟨yen⟩

end LeanCents
