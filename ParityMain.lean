import Lean.Data.Json
import Leancent

open Lean (Json)
open Leancent
open Leancent.Bindings

private def expectedCategories : List String :=
  ["allocate", "arithmetic", "div", "format", "mulDiv", "percent", "split", "total"]

private def expectedCategoryCounts : List (String × Nat) :=
  [("allocate", 14), ("arithmetic", 6), ("div", 12), ("format", 12),
   ("mulDiv", 14), ("percent", 13), ("split", 5), ("total", 5)]

private def expectedTotalCases : Nat := 81

private def fail {α : Type} (msg : String) : Except String α :=
  .error msg

private def getField (j : Json) (k : String) : Except String Json :=
  j.getObjVal? k

private def getStr (j : Json) (k : String) : Except String String := do
  let v ← getField j k
  v.getStr?

private def getArr (j : Json) (k : String) : Except String (Array Json) := do
  let v ← getField j k
  v.getArr?

private def parseCurrency (s : String) : Except String Currency :=
  match s with
  | "USD" => .ok .USD
  | "JPY" => .ok .JPY
  | other => fail s!"unknown currency: {other}"

private def parseMode (s : String) : Except String RoundingMode :=
  match s with
  | "halfUp" => .ok .halfUp
  | "halfEven" => .ok .halfEven
  | other => fail s!"unknown rounding mode: {other}"

private def parseNatStr (s : String) : Except String Nat :=
  match s.toNat? with
  | some n => .ok n
  | none => fail s!"invalid Nat string: {s}"

private def parseIntStr (s : String) : Except String Int :=
  match s.toInt? with
  | some n => .ok n
  | none => fail s!"invalid Int string: {s}"

private def parseTaggedPair (j : Json) : Except String TaggedMoney := do
  let arr ← j.getArr?
  if arr.size != 2 then
    fail s!"expected 2-element [currency, amount] array, got {arr.size}"
  let cStr ← arr[0]!.getStr?
  let aStr ← arr[1]!.getStr?
  let c ← parseCurrency cStr
  let a ← parseIntStr aStr
  pure (mkMoney c a)

private def parseOptIntList (j : Json) : Except String (Option (List Int)) := do
  if j.isNull then
    pure none
  else
    let arr ← j.getArr?
    let mut out : Array Int := Array.mkEmpty arr.size
    for item in arr do
      let s ← item.getStr?
      out := out.push (← parseIntStr s)
    pure (some out.toList)

private def parseOptInt (j : Json) : Except String (Option Int) := do
  if j.isNull then
    pure none
  else
    let s ← j.getStr?
    pure (some (← parseIntStr s))

private def parseOptTaggedPair (j : Json) : Except String (Option TaggedMoney) := do
  if j.isNull then
    pure none
  else
    pure (some (← parseTaggedPair j))

private def checkUniqueKeys (category kind : String) (keys : Array String) : Except String Unit := do
  let sorted := keys.qsort (· < ·)
  for i in [1:sorted.size] do
    if sorted[i - 1]! == sorted[i]! then
      fail s!"category '{category}' has duplicate {kind}: {sorted[i]!}"

private def checkMoneyListResult (label : String) (c : Currency)
    (actual : Option (List TaggedMoney)) (expected : Option (List Int)) : Except String Unit := do
  match actual, expected with
  | none, none => pure ()
  | some parts, some expAmts =>
    let gotAmts := parts.map (·.amount)
    if gotAmts != expAmts then
      fail s!"{label}: expected {repr expAmts}, got {repr gotAmts}"
    for p in parts do
      if p.currency != c then
        fail s!"{label}: currency mismatch {repr p.currency} != {repr c}"
  | got, exp =>
    fail s!"{label}: expected {repr exp}, got {repr (got.map (·.map (·.amount)))}"

private def checkMoneyOptResult (label : String) (c : Currency)
    (actual : Option TaggedMoney) (expected : Option Int) : Except String Unit := do
  match actual, expected with
  | none, none => pure ()
  | some res, some expAmt =>
    if res.currency != c || res.amount != expAmt then
      fail s!"{label}: expected ({repr c}, {expAmt}), got ({repr res.currency}, {res.amount})"
  | got, exp =>
    fail s!"{label}: expected {repr exp}, got {repr got}"

private def checkAllocate (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'allocate' has 0 cases"
  let mut names : Array String := Array.mkEmpty cases.size
  let mut inputs : Array String := Array.mkEmpty cases.size
  for item in cases do
    let name ← getStr item "name"
    names := names.push name
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let wArr ← getArr item "weights"
    let mut ws : Array Nat := Array.mkEmpty wArr.size
    for wj in wArr do
      ws := ws.push (← parseNatStr (← wj.getStr?))
    let wsList := ws.toList
    inputs := inputs.push s!"{repr c}:{amt}:{repr wsList}"
    let expected ← parseOptIntList (← getField item "expected")
    checkMoneyListResult s!"allocate/{name}" c (Bindings.allocate? (mkMoney c amt) wsList) expected
  checkUniqueKeys "allocate" "case name" names
  checkUniqueKeys "allocate" "input tuple" inputs
  pure names.size

private def checkSplit (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'split' has 0 cases"
  let mut names : Array String := Array.mkEmpty cases.size
  let mut inputs : Array String := Array.mkEmpty cases.size
  for item in cases do
    let name ← getStr item "name"
    names := names.push name
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let k ← parseNatStr (← getStr item "k")
    inputs := inputs.push s!"{repr c}:{amt}:{k}"
    let expected ← parseOptIntList (← getField item "expected")
    checkMoneyListResult s!"split/{name}" c (Bindings.split? (mkMoney c amt) k) expected
  checkUniqueKeys "split" "case name" names
  checkUniqueKeys "split" "input tuple" inputs
  pure names.size

private def checkDiv (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'div' has 0 cases"
  let mut names : Array String := Array.mkEmpty cases.size
  let mut inputs : Array String := Array.mkEmpty cases.size
  for item in cases do
    let name ← getStr item "name"
    names := names.push name
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let d ← parseNatStr (← getStr item "d")
    let mode ← parseMode (← getStr item "mode")
    inputs := inputs.push s!"{repr c}:{amt}:{d}:{repr mode}"
    let expected ← parseOptInt (← getField item "expected")
    checkMoneyOptResult s!"div/{name}" c (Bindings.div? (mkMoney c amt) d mode) expected
  checkUniqueKeys "div" "case name" names
  checkUniqueKeys "div" "input tuple" inputs
  pure names.size

private def checkMulDiv (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'mulDiv' has 0 cases"
  let mut names : Array String := Array.mkEmpty cases.size
  let mut inputs : Array String := Array.mkEmpty cases.size
  for item in cases do
    let name ← getStr item "name"
    names := names.push name
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let num ← parseNatStr (← getStr item "num")
    let den ← parseNatStr (← getStr item "den")
    let mode ← parseMode (← getStr item "mode")
    inputs := inputs.push s!"{repr c}:{amt}:{num}:{den}:{repr mode}"
    let expected ← parseOptInt (← getField item "expected")
    checkMoneyOptResult s!"mulDiv/{name}" c (Bindings.mulDiv? (mkMoney c amt) num den mode) expected
  checkUniqueKeys "mulDiv" "case name" names
  checkUniqueKeys "mulDiv" "input tuple" inputs
  pure names.size

private def checkPercent (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'percent' has 0 cases"
  let mut names : Array String := Array.mkEmpty cases.size
  let mut inputs : Array String := Array.mkEmpty cases.size
  for item in cases do
    let name ← getStr item "name"
    names := names.push name
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let mantissa ← parseNatStr (← getStr item "mantissa")
    let exponent ← parseNatStr (← getStr item "exponent")
    let mode ← parseMode (← getStr item "mode")
    inputs := inputs.push s!"{repr c}:{amt}:{mantissa}:{exponent}:{repr mode}"
    let expected ← parseIntStr (← getStr item "expected")
    let res := Bindings.percent (mkMoney c amt) (mkRate mantissa exponent) mode
    if res.currency != c || res.amount != expected then
      fail s!"percent/{name}: expected ({repr c}, {expected}), got ({repr res.currency}, {res.amount})"
  checkUniqueKeys "percent" "case name" names
  checkUniqueKeys "percent" "input tuple" inputs
  pure names.size

private def checkArithmetic (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'arithmetic' has 0 cases"
  let mut keys : Array String := Array.mkEmpty cases.size
  for item in cases do
    let op ← getStr item "op"
    let a ← parseTaggedPair (← getField item "a")
    let b ← parseTaggedPair (← getField item "b")
    keys := keys.push s!"{op}:{repr a}:{repr b}"
    let expected ← parseOptTaggedPair (← getField item "expected")
    let actual ←
      match op with
      | "add" => pure (Bindings.add? a b)
      | "sub" => pure (Bindings.sub? a b)
      | other => fail s!"arithmetic: unknown op '{other}'"
    if actual != expected then
      fail s!"arithmetic/{op}: expected {repr expected}, got {repr actual}"
  checkUniqueKeys "arithmetic" "input tuple" keys
  pure keys.size

private def checkTotal (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'total' has 0 cases"
  let mut keys : Array String := Array.mkEmpty cases.size
  for item in cases do
    let c ← parseCurrency (← getStr item "currency")
    let rawItems ← getArr item "items"
    let mut ms : Array TaggedMoney := Array.mkEmpty rawItems.size
    for raw in rawItems do
      ms := ms.push (← parseTaggedPair raw)
    let msList := ms.toList
    keys := keys.push s!"{repr c}:{repr msList}"
    let expected ← parseOptInt (← getField item "expected")
    checkMoneyOptResult s!"total/{repr c}" c (Bindings.total? c msList) expected
  checkUniqueKeys "total" "input tuple" keys
  pure keys.size

private def checkFormat (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'format' has 0 cases"
  let mut keys : Array String := Array.mkEmpty cases.size
  for item in cases do
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    keys := keys.push s!"{repr c}:{amt}"
    let expected ← getStr item "expected"
    let actual := Bindings.format (mkMoney c amt)
    if actual != expected then
      fail s!"format/{repr c}/{amt}: expected {repr expected}, got {repr actual}"
  checkUniqueKeys "format" "input tuple" keys
  pure keys.size

private def runFixture (root : Json) : Except String Nat := do
  let obj ← root.getObj?
  let keys := (obj.toList.map (·.1)).mergeSort (· ≤ ·)
  if keys != expectedCategories then
    fail s!"fixture categories mismatch: expected {repr expectedCategories}, got {repr keys}"
  let mut totalInJson := 0
  for (k, expectedCount) in expectedCategoryCounts do
    let arr ← getArr root k
    if arr.size != expectedCount then
      fail s!"category '{k}' case count mismatch: expected {expectedCount}, got {arr.size}"
    totalInJson := totalInJson + arr.size
  if totalInJson != expectedTotalCases then
    fail s!"fixture total case count mismatch: expected {expectedTotalCases}, got {totalInJson}"
  let nAllocate ← checkAllocate (← getArr root "allocate")
  let nSplit ← checkSplit (← getArr root "split")
  let nDiv ← checkDiv (← getArr root "div")
  let nMulDiv ← checkMulDiv (← getArr root "mulDiv")
  let nPercent ← checkPercent (← getArr root "percent")
  let nArith ← checkArithmetic (← getArr root "arithmetic")
  let nTotal ← checkTotal (← getArr root "total")
  let nFormat ← checkFormat (← getArr root "format")
  let totalRan := nAllocate + nSplit + nDiv + nMulDiv + nPercent + nArith + nTotal + nFormat
  if totalRan != expectedTotalCases then
    fail s!"total case count mismatch: ran {totalRan}, expected {expectedTotalCases}"
  pure totalRan

def main (args : List String) : IO UInt32 := do
  if args.length > 1 then
    IO.eprintln "usage: leancent_parity [CASES.json]"
    return 2
  let path := args.headD "bindings/parity-cases.json"
  let content ←
    try IO.FS.readFile path
    catch e =>
      IO.eprintln s!"FAIL: cannot read {path}: {e}"
      return 1
  match Json.parse content >>= runFixture with
  | .ok count =>
    IO.println s!"{count}/{count} shared parity fixture cases passed in Lean (Leancent.Bindings)"
    pure 0
  | .error err =>
    IO.eprintln s!"FAIL: {err}"
    pure 1
