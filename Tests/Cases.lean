import LeanCents

/-!
Test cases shared by the compile-time checks (`#guard`) and the runtime test
driver. Each case is a name and a boolean that must be `true`.
-/

namespace LeanCents.Tests

open LeanCents

def amounts {c : Currency} (xs : List (Money c)) : List Int := xs.map (·.amount)

def splitAmounts {c : Currency} (m : Money c) (k : Nat) : Option (List Int) :=
  (m.split? k).map amounts

def divAmount {c : Currency} (m : Money c) (d : Nat) (mode : RoundingMode) : Option Int :=
  (m.div? d mode).map (·.amount)

open RoundingMode in
def cases : List (String × Bool) := [
  -- construction and formatting
  ("usd amount", (usd 1234).amount == 1234),
  ("jpy amount", (jpy 500).amount == 500),
  ("format usd", toString (usd 1234) == "USD 12.34"),
  ("format usd small", toString (usd 5) == "USD 0.05"),
  ("format usd negative", toString (usd (-5)) == "USD -0.05"),
  ("format jpy", toString (jpy 500) == "JPY 500"),
  ("format jpy negative", toString (jpy (-500)) == "JPY -500"),
  -- same-currency arithmetic
  ("usd add", usd 150 + usd 250 == usd 400),
  ("usd sub", usd 150 - usd 250 == usd (-100)),
  ("jpy add", jpy 100 + jpy 1 == jpy 101),
  ("neg", -(usd 7) == usd (-7)),
  ("zero", (0 : Money .USD) == usd 0),
  ("total", Money.total [usd 1, usd 2, usd (-4)] == usd (-1)),
  -- split
  ("split 10000 / 3", splitAmounts (usd 10000) 3 == some [3334, 3333, 3333]),
  ("split -10000 / 3", splitAmounts (usd (-10000)) 3 == some [-3334, -3333, -3333]),
  ("split 0 / 3", splitAmounts (usd 0) 3 == some [0, 0, 0]),
  ("split 2 / 5 (more parts than cents)", splitAmounts (usd 2) 5 == some [1, 1, 0, 0, 0]),
  ("split -2 / 5", splitAmounts (usd (-2)) 5 == some [-1, -1, 0, 0, 0]),
  ("split 7 / 1", splitAmounts (jpy 7) 1 == some [7]),
  ("split 9 / 3 exact", splitAmounts (jpy 9) 3 == some [3, 3, 3]),
  ("split by 0 rejected", splitAmounts (usd 100) 0 == none),
  ("split 0 by 0 rejected", splitAmounts (usd 0) 0 == none),
  ("split total kept", ((usd 10001).split? 7).map Money.total == some (usd 10001)),
  ("split length", ((usd 10001).split? 7).map List.length == some 7),
  -- halfUp
  ("halfUp 5/2", divAmount (usd 5) 2 halfUp == some 3),
  ("halfUp -5/2 away from zero", divAmount (usd (-5)) 2 halfUp == some (-3)),
  ("halfUp 7/2", divAmount (usd 7) 2 halfUp == some 4),
  ("halfUp -7/2", divAmount (usd (-7)) 2 halfUp == some (-4)),
  ("halfUp 1/3", divAmount (usd 1) 3 halfUp == some 0),
  ("halfUp 2/3", divAmount (usd 2) 3 halfUp == some 1),
  ("halfUp -2/3", divAmount (usd (-2)) 3 halfUp == some (-1)),
  ("halfUp -1/3", divAmount (usd (-1)) 3 halfUp == some 0),
  ("halfUp 10000/3", divAmount (usd 10000) 3 halfUp == some 3333),
  ("halfUp 0/7", divAmount (usd 0) 7 halfUp == some 0),
  -- halfEven
  ("halfEven 5/2", divAmount (usd 5) 2 halfEven == some 2),
  ("halfEven 7/2", divAmount (usd 7) 2 halfEven == some 4),
  ("halfEven -5/2", divAmount (usd (-5)) 2 halfEven == some (-2)),
  ("halfEven -7/2", divAmount (usd (-7)) 2 halfEven == some (-4)),
  ("halfEven 25/10", divAmount (usd 25) 10 halfEven == some 2),
  ("halfEven 35/10", divAmount (usd 35) 10 halfEven == some 4),
  ("halfEven 26/10", divAmount (usd 26) 10 halfEven == some 3),
  ("halfEven 24/10", divAmount (usd 24) 10 halfEven == some 2),
  ("halfEven -26/10", divAmount (usd (-26)) 10 halfEven == some (-3)),
  ("halfEven -24/10", divAmount (usd (-24)) 10 halfEven == some (-2)),
  ("halfEven 0/7", divAmount (usd 0) 7 halfEven == some 0),
  -- exact division and division by zero
  ("exact 100/4", divAmount (jpy 100) 4 halfEven == some 25),
  ("exact -100/4", divAmount (jpy (-100)) 4 halfUp == some (-25)),
  ("div by 0 rejected (halfUp)", divAmount (usd 100) 0 halfUp == none),
  ("div by 0 rejected (halfEven)", divAmount (usd 100) 0 halfEven == none)
]

end LeanCents.Tests
