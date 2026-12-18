import Lean.Data.Json
import LeanCents

open Lean (Json)
open LeanCents
open LeanCents.Bindings

private def expectedCategories : List String :=
  ["allocate", "arithmetic", "div", "format", "percent", "split", "total"]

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
    let mut out : List Int := []
    for item in arr do
      let s ← item.getStr?
      let n ← parseIntStr s
      out := out ++ [n]
    pure (some out)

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

private def checkAllocate (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'allocate' has 0 cases"
  let mut count := 0
  for item in cases do
    let name ← getStr item "name"
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let wArr ← getArr item "weights"
    let mut ws : List Nat := []
    for wj in wArr do
      ws := ws ++ [← parseNatStr (← wj.getStr?)]
    let expected ← parseOptIntList (← getField item "expected")
    let actual := (Bindings.allocate? (mkMoney c amt) ws).map (·.map (·.amount))
    if actual != expected then
      fail s!"allocate/{name}: expected {repr expected}, got {repr actual}"
    match Bindings.allocate? (mkMoney c amt) ws with
    | some parts =>
      for p in parts do
        if p.currency != c then
          fail s!"allocate/{name}: currency mismatch {repr p.currency} != {repr c}"
    | none => pure ()
    count := count + 1
  if count != cases.size then
    fail s!"allocate count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkSplit (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'split' has 0 cases"
  let mut count := 0
  for item in cases do
    let name ← getStr item "name"
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let k ← parseNatStr (← getStr item "k")
    let expected ← parseOptIntList (← getField item "expected")
    let actual := (Bindings.split? (mkMoney c amt) k).map (·.map (·.amount))
    if actual != expected then
      fail s!"split/{name}: expected {repr expected}, got {repr actual}"
    count := count + 1
  if count != cases.size then
    fail s!"split count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkDiv (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'div' has 0 cases"
  let mut count := 0
  for item in cases do
    let name ← getStr item "name"
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let d ← parseNatStr (← getStr item "d")
    let mode ← parseMode (← getStr item "mode")
    let expected ← parseOptInt (← getField item "expected")
    let actual := (Bindings.div? (mkMoney c amt) d mode).map (·.amount)
    if actual != expected then
      fail s!"div/{name}: expected {repr expected}, got {repr actual}"
    count := count + 1
  if count != cases.size then
    fail s!"div count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkPercent (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'percent' has 0 cases"
  let mut count := 0
  for item in cases do
    let name ← getStr item "name"
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let mantissa ← parseNatStr (← getStr item "mantissa")
    let exponent ← parseNatStr (← getStr item "exponent")
    let mode ← parseMode (← getStr item "mode")
    let expected ← parseIntStr (← getStr item "expected")
    let res := Bindings.percent (mkMoney c amt) (mkRate mantissa exponent) mode
    if res.currency != c || res.amount != expected then
      fail s!"percent/{name}: expected ({repr c}, {expected}), got ({repr res.currency}, {res.amount})"
    count := count + 1
  if count != cases.size then
    fail s!"percent count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkArithmetic (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'arithmetic' has 0 cases"
  let mut count := 0
  for item in cases do
    let op ← getStr item "op"
    let a ← parseTaggedPair (← getField item "a")
    let b ← parseTaggedPair (← getField item "b")
    let expected ← parseOptTaggedPair (← getField item "expected")
    let actual ←
      match op with
      | "add" => pure (Bindings.add? a b)
      | "sub" => pure (Bindings.sub? a b)
      | other => fail s!"arithmetic: unknown op '{other}'"
    if actual != expected then
      fail s!"arithmetic/{op}: expected {repr expected}, got {repr actual}"
    count := count + 1
  if count != cases.size then
    fail s!"arithmetic count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkTotal (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'total' has 0 cases"
  let mut count := 0
  for item in cases do
    let c ← parseCurrency (← getStr item "currency")
    let rawItems ← getArr item "items"
    let mut ms : List TaggedMoney := []
    for raw in rawItems do
      ms := ms ++ [← parseTaggedPair raw]
    let expected ← parseOptInt (← getField item "expected")
    let actual := (Bindings.total? c ms).map (·.amount)
    if actual != expected then
      fail s!"total/{repr c}: expected {repr expected}, got {repr actual}"
    count := count + 1
  if count != cases.size then
    fail s!"total count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def checkFormat (cases : Array Json) : Except String Nat := do
  if cases.isEmpty then fail "category 'format' has 0 cases"
  let mut count := 0
  for item in cases do
    let c ← parseCurrency (← getStr item "currency")
    let amt ← parseIntStr (← getStr item "amount")
    let expected ← getStr item "expected"
    let actual := Bindings.format (mkMoney c amt)
    if actual != expected then
      fail s!"format/{repr c}/{amt}: expected {repr expected}, got {repr actual}"
    count := count + 1
  if count != cases.size then
    fail s!"format count mismatch: ran {count}, fixture has {cases.size}"
  pure count

private def expectedCategoryCounts : List (String × Nat) :=
  [("allocate", 12), ("arithmetic", 4), ("div", 7), ("format", 4),
   ("percent", 8), ("split", 5), ("total", 2)]

private def expectedTotalCases : Nat := 42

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
  let nPercent ← checkPercent (← getArr root "percent")
  let nArith ← checkArithmetic (← getArr root "arithmetic")
  let nTotal ← checkTotal (← getArr root "total")
  let nFormat ← checkFormat (← getArr root "format")
  let totalRan := nAllocate + nSplit + nDiv + nPercent + nArith + nTotal + nFormat
  if totalRan != expectedTotalCases then
    fail s!"total case count mismatch: ran {totalRan}, expected {expectedTotalCases}"
  pure totalRan

def main (args : List String) : IO UInt32 := do
  let path := args.headD "bindings/parity-cases.json"
  let content ← IO.FS.readFile path
  match Json.parse content >>= runFixture with
  | .ok count =>
    IO.println s!"{count}/{count} shared parity fixture cases passed in Lean (LeanCents.Bindings)"
    pure 0
  | .error err =>
    IO.eprintln s!"FAIL: {err}"
    pure 1
