import Leancent

namespace Leancent.Tests

#guard (usd 1).allocateLargest? [] == none
#guard (usd 0).allocateLargest? [0, 0] == none
#guard (usd 0).allocateLargest [0, 2] == [usd 0, usd 0]
#guard (usd 1).allocateLargest [1, 3, 2] == [usd 0, usd 1, usd 0]
#guard (usd 2).allocateLargest [1, 1, 1, 1] == [usd 1, usd 1, usd 0, usd 0]
#guard (usd 2).allocateLargest [1, 0, 2, 3] == [usd 0, usd 0, usd 1, usd 1]
#guard (jpy (-11)).allocateLargest [0, 1, 2] == [jpy 0, jpy (-4), jpy (-7)]
#guard (usd (-1)).allocateLargest [0, 1, 1] == [usd 0, usd (-1), usd 0]
#guard (jpy 123456789012345678901).allocateLargest [42] == [jpy 123456789012345678901]
#guard (usd 5).allocateLargest [3, 3, 3, 1] == [usd 2, usd 2, usd 1, usd 0]

private def journal : Ledger .USD :=
  (({} : Ledger .USD).post (.transfer "cash" "sales" (usd 100))).post
    (.transfer "cash" "sales" (usd (-25)))

#guard journal.balance "cash" == usd (-75)
#guard journal.balance "sales" == usd 75
#guard journal.balance "missing" == usd 0
#guard journal.balances.length == 2
#guard journal.net == usd 0
#guard (journal.post (.transfer "cash" "cash" (usd 10))).balance "cash" == usd (-75)
#guard (Transaction.check? [⟨"cash", usd 2⟩, ⟨"tax", usd (-1)⟩]).isNone
#guard (Transaction.check? (c := .JPY) []).isSome
#guard match Transaction.check? [⟨"cash", jpy (-5)⟩, ⟨"tax", jpy 1⟩, ⟨"sales", jpy 4⟩] with
  | none => false
  | some t =>
    let l := ({} : Ledger .JPY).post t
    l.balance "cash" == jpy (-5) && l.balance "sales" == jpy 4 && l.net == jpy 0

example : True := by
  fail_if_success (have _x : Posting .USD := ⟨"cash", jpy 1⟩)
  fail_if_success (have _x := journal.post (.transfer "a" "b" (jpy 1)))
  fail_if_success (have _x : List (Money .USD) := (usd 1).allocateLargest [0])
  trivial

end Leancent.Tests
