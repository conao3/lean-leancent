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
  -- allocation by weights
  ("allocate 50/30/20", amounts ((usd 10000).allocate [50, 30, 20]) == [5000, 3000, 2000]),
  ("allocate 10 cents 9x1+91 regression",
    amounts ((usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]) == [1, 0, 0, 0, 0, 0, 0, 0, 0, 9]),
  ("allocate 2 cents 1/1/98", amounts ((usd 2).allocate [1, 1, 98]) == [1, 0, 1]),
  ("allocate remainder first", amounts ((usd 100).allocate [1, 1, 1]) == [34, 33, 33]),
  ("allocate leading zero", amounts ((usd 100).allocate [0, 1, 2]) == [0, 34, 66]),
  ("allocate zero weight", amounts ((usd 100).allocate [1, 0, 1]) == [50, 0, 50]),
  ("allocate trailing zero", amounts ((usd 7).allocate [2, 0]) == [7, 0]),
  ("allocate multiple zeros", amounts ((usd 7).allocate [0, 0, 5, 0]) == [0, 0, 7, 0]),
  ("allocate negative", amounts ((usd (-100)).allocate [1, 1, 1]) == [-34, -33, -33]),
  ("allocate negative 9x1+91",
    amounts ((usd (-10)).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]) == [-1, 0, 0, 0, 0, 0, 0, 0, 0, -9]),
  ("allocate negative 1/1/98", amounts ((usd (-2)).allocate [1, 1, 98]) == [-1, 0, -1]),
  ("allocate large weights",
    amounts ((usd 10000).allocate [1000000000, 2000000000, 3000000000]) == [1667, 3333, 5000]),
  ("allocate large weights skewed",
    amounts ((usd 10).allocate [1000000000, 1000000000, 98000000000]) == [1, 0, 9]),
  ("allocate zero amount", amounts ((usd 0).allocate [2, 3]) == [0, 0]),
  ("allocate? empty", ((usd 100).allocate? []).isNone),
  ("allocate? all zero", ((usd 100).allocate? [0, 0]).isNone),
  ("allocate? total", ((usd 9999).allocate? [3, 7, 0, 5]).map Money.total == some (usd 9999)),
  ("allocate? length", ((usd 1).allocate? [3, 7, 0, 5]).map List.length == some 4),
  -- percentages
  ("percent 8.25 halfEven exact", ((usd 10000).percent 8.25 .halfEven).amount == 825),
  ("percent 8.25 halfUp exact", ((usd 10000).percent 8.25 .halfUp).amount == 825),
  ("percent 8.25 halfEven tie down", ((usd 200).percent 8.25 .halfEven).amount == 16),
  ("percent 8.25 halfUp tie up", ((usd 200).percent 8.25 .halfUp).amount == 17),
  ("percent 8.25 halfEven tie up", ((usd 600).percent 8.25 .halfEven).amount == 50),
  ("percent 8.25 halfUp tie up 600", ((usd 600).percent 8.25 .halfUp).amount == 50),
  ("percent 8.25 halfEven negative tie", ((usd (-200)).percent 8.25 .halfEven).amount == -16),
  ("percent 8.25 halfUp negative tie", ((usd (-200)).percent 8.25 .halfUp).amount == -17),
  ("percent 8.25 non-tie halfEven", ((usd 100).percent 8.25 .halfEven).amount == 8),
  ("percent 8.25 non-tie halfUp", ((usd 100).percent 8.25 .halfUp).amount == 8),
  ("percent literal", (8.25 : Rate) == ⟨825, 2⟩),
  ("percent 100", ((usd 1234).percent 100 .halfEven).amount == 1234),
  ("percent halfEven tie down", ((usd 1).percent 50 .halfEven).amount == 0),
  ("percent halfEven tie up", ((usd 3).percent 50 .halfEven).amount == 2),
  ("percent halfUp tie", ((usd 1).percent 50 .halfUp).amount == 1),
  ("percent negative tie", ((usd (-1)).percent 50 .halfUp).amount == -1),
  ("percent small rate", ((usd 300).percent 0.5 .halfEven).amount == 2),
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
  ("div by 0 rejected (halfEven)", divAmount (usd 100) 0 halfEven == none),
  -- stack-safe 4096-item regressions (mixed weights, zeros, signed amounts, late currency mismatch)
  ("total 4096 signed items",
    let n : Nat := 4096
    let ms := (List.range n).map (fun i =>
      let v : Int := (if i % 3 == 0 then -1 else 1) * ((i + 1 : Nat) : Int)
      Bindings.usd v)
    let expected := (List.range n).foldl (fun acc i =>
      acc + (if i % 3 == 0 then -1 else 1) * ((i + 1 : Nat) : Int)) (0 : Int)
    Bindings.total? .USD ms == some (Bindings.usd expected)),
  ("total 4096 late currency mismatch",
    let ms := List.replicate 4095 (Bindings.usd 1) ++ [Bindings.jpy 1]
    Bindings.total? .USD ms == none),
  ("allocate 4096 mixed/zero/signed exact order and total",
    let n : Nat := 4096
    let ws := (List.range n).map (fun i => if i % 7 == 0 then 0 else (i % 5) + 1)
    let totalW := ws.foldl (· + ·) 0
    match Bindings.allocate? (Bindings.usd (-100000)) ws with
    | none => false
    | some shares =>
      let okOrder :=
        (ws.zip shares).foldl (fun (st : Nat × Bool) (p : Nat × TaggedMoney) =>
          let rem' := st.1 - p.1
          let exp : Int := -(((100000 * st.1 / totalW - 100000 * rem' / totalW : Nat) : Int))
          (rem', st.2 && p.2.currency == .USD && p.2.amount == exp)) (totalW, true)
      shares.length == n && okOrder.2 &&
        Bindings.total? .USD shares == some (Bindings.usd (-100000))),
  ("split 4096 signed exact order and total",
    let n : Nat := 4096
    match Bindings.split? (Bindings.usd (-100000)) n with
    | none => false
    | some parts =>
      let q : Int := -(100000 / 4096 : Int)
      let r : Nat := 100000 % 4096
      let okFirst := (parts.take r).all (fun p => p.currency == .USD && p.amount == q - 1)
      let okRest := (parts.drop r).all (fun p => p.currency == .USD && p.amount == q)
      parts.length == n && okFirst && okRest &&
        Bindings.total? .USD parts == some (Bindings.usd (-100000))),
  -- deterministic prefix order & allocate vs split distinction
  ("allocate 2 cents by [1,1,1,1] differs from split 4",
    amounts ((usd 2).allocate [1, 1, 1, 1]) == [1, 0, 1, 0] &&
      amounts ((usd 2).split 4) == [1, 1, 0, 0]),
  ("allocate prefix order k=0..6 with negative and zero weights",
    let ws : List Nat := [0, 1, 0, 1, 98]
    let m := usd (-10)
    let shares := m.allocate ws
    [0, 1, 2, 3, 4, 5, 6].all (fun k =>
      (Money.total (shares.take k)).amount ==
        m.amount.sign * ((m.amount.natAbs - m.amount.natAbs * (ws.drop k).sum / ws.sum : Nat) : Int))),
  -- mulDiv / proration regressions (exact product rounded once vs daily rounding)
  ("mulDiv proration $100 x 17/31 = $54.84 (differs from daily-rounded $54.91)",
    let prorated := (usd 10000).mulDiv 17 31 .halfEven
    let dailyFirst := ((usd 10000).divRound 31 .halfEven).amount * 17
    prorated == usd 5484 && dailyFirst == 5491 && prorated.amount != dailyFirst),
  ("mulDiv proration $100 x 17/31 halfUp",
    (usd 10000).mulDiv 17 31 .halfUp == usd 5484),
  ("mulDiv negative proration -$100 x 17/31",
    (usd (-10000)).mulDiv 17 31 .halfEven == usd (-5484) &&
      (usd (-10000)).mulDiv 17 31 .halfUp == usd (-5484)),
  ("mulDiv ties both signs and modes",
    (usd 10).mulDiv 1 4 .halfEven == usd 2 &&
      (usd 10).mulDiv 1 4 .halfUp == usd 3 &&
      (usd (-10)).mulDiv 1 4 .halfEven == usd (-2) &&
      (usd (-10)).mulDiv 1 4 .halfUp == usd (-3) &&
      (usd 10).mulDiv 3 4 .halfEven == usd 8 &&
      (usd (-10)).mulDiv 3 4 .halfEven == usd (-8)),
  ("mulDiv zero numerator, zero amount, exact divisibility",
    (usd 10000).mulDiv 0 31 .halfEven == usd 0 &&
      (jpy 0).mulDiv 17 31 .halfUp == jpy 0 &&
      (jpy 100).mulDiv 3 4 .halfEven == jpy 75),
  ("mulDiv? zero denominator rejected",
    (usd 10000).mulDiv? 17 0 .halfEven == none &&
      (usd 10000).mulDiv? 17 0 .halfUp == none)
]

end LeanCents.Tests
