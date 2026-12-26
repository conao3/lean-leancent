import Leancent

open Leancent

private def render (xs : List (Money c)) : String :=
  String.intercalate " " (xs.map (toString ·.amount))

private def parsePostings (c : Currency) : List String → Option (List (Posting c))
  | [] => some []
  | name :: value :: rest => do
    guard (!name.isEmpty)
    return ⟨name, ⟨← value.toInt?⟩⟩ :: (← parsePostings c rest)
  | [_] => none

private def run (c : Currency) (op : String) (args : List String) : Option String := do
  match op, args with
  | "split", [value, count] =>
    let m : Money c := ⟨← value.toInt?⟩
    return render (← m.split? (← count.toNat?))
  | "allocate", value :: weights =>
    let m : Money c := ⟨← value.toInt?⟩
    return render (← m.allocateLargest? (← weights.mapM String.toNat?))
  | "ledger", _ :: _ =>
    let t ← Transaction.check? (← parsePostings c args)
    let l := ({} : Ledger c).post t
    return String.intercalate "\n" (l.balances.map fun b => s!"{b.account} {b.delta}")
  | _, _ => none

def main (args : List String) : IO UInt32 := do
  let result := match args with
    | op :: "USD" :: rest => run .USD op rest
    | op :: "JPY" :: rest => run .JPY op rest
    | _ => none
  match result with
  | some output =>
    IO.println output
    return 0
  | none =>
    IO.eprintln "Expected split CUR AMOUNT COUNT, allocate CUR AMOUNT WEIGHT..., or ledger CUR ACCOUNT DELTA..."
    IO.eprintln "Use USD or JPY, integer minor units, positive count or weight sum, and balanced postings."
    return 1
