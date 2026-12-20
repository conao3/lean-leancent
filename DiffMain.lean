import Lean.Data.Json
import LeanCents

/-!
Deterministic random differential cases for the generated bindings.

`lake exe leancents_diffgen [--seed N] [--per-op N] OUTPUT` writes random inputs together with
the outputs of `LeanCents.Bindings` as JSON. The seed defaults to `defaultSeed`; the
`LEANCENTS_DIFF_SEED` environment variable overrides it, and `--seed` overrides both. Each
operation starts with fixed edge cases (zero divisors, empty and all-zero weights, currency
mismatches, zero, amounts beyond 64 bits) followed by splitmix64-generated inputs.
-/

open Lean (Json)
open LeanCents
open LeanCents.Bindings

private def defaultSeed : Nat := 20261220

private def defaultPerOp : Nat := 100

private def ops : List String :=
  ["add", "allocate", "div", "format", "mulDiv", "percent", "split", "sub", "total"]

private abbrev Gen := StateM UInt64

/-- splitmix64. -/
private def next : Gen UInt64 := do
  let s := (← get) + 0x9E3779B97F4A7C15
  set s
  let z := (s ^^^ (s >>> 30)) * 0xBF58476D1CE4E5B9
  let z := (z ^^^ (z >>> 27)) * 0x94D049BB133111EB
  pure (z ^^^ (z >>> 31))

/-- Uniform-ish natural in `[0, bound)`; `bound` must be positive. -/
private def below (bound : Nat) : Gen Nat := do
  pure ((← next).toNat % bound)

private def range (lo hi : Nat) : Gen Nat := do
  pure (lo + (← below (hi - lo + 1)))

private def chance (percent : Nat) : Gen Bool := do
  pure ((← below 100) < percent)

/-- A natural with up to `words` random 64-bit words. -/
private def wide (words : Nat) : Gen Nat := do
  let mut n := 0
  for _ in [0:words] do
    n := n * 2 ^ 64 + (← next).toNat
  pure n

private def genCurrency : Gen Currency := do
  pure (if (← below 2) = 0 then .USD else .JPY)

private def otherCurrency : Currency → Currency
  | .USD => .JPY
  | .JPY => .USD

private def genMode : Gen RoundingMode := do
  pure (if (← below 2) = 0 then .halfUp else .halfEven)

private def genMagnitude : Gen Nat := do
  match ← below 5 with
  | 0 => pure 0
  | 1 => range 1 1000
  | 2 => range 1 1000000000000
  | 3 => wide 2
  | _ => pure (2 ^ 63 + (← range 0 4) - 2)

private def genAmount : Gen Int := do
  let n ← genMagnitude
  pure (if (← below 2) = 0 then (n : Int) else -(n : Int))

private def genWeight : Gen Nat := do
  match ← below 6 with
  | 0 | 1 => pure 0
  | 2 | 3 => range 1 10
  | 4 => range 1 1000000
  | _ => wide 2

private def genWeights : Gen (List Nat) := do
  let len ← range 0 8
  let mut ws : Array Nat := #[]
  for _ in [0:len] do
    ws := ws.push (← genWeight)
  pure ws.toList

private def genDivisor : Gen Nat := do
  match ← below 6 with
  | 0 => pure 0
  | 1 | 2 => range 1 10
  | 3 | 4 => range 1 1000000
  | _ => wide 2

private def genMoney : Gen TaggedMoney := do
  pure (mkMoney (← genCurrency) (← genAmount))

private def currencyJson (c : Currency) : Json := Json.str c.code

private def intJson (n : Int) : Json := Json.str (toString n)

private def natJson (n : Nat) : Json := Json.str (toString n)

private def modeJson : RoundingMode → Json
  | .halfUp => Json.str "halfUp"
  | .halfEven => Json.str "halfEven"

private def moneyJson (m : TaggedMoney) : Json :=
  Json.arr #[currencyJson m.currency, intJson m.amount]

private def optMoneyJson : Option TaggedMoney → Json
  | none => Json.null
  | some m => moneyJson m

private def optMoneyListJson : Option (List TaggedMoney) → Json
  | none => Json.null
  | some ms => Json.arr (ms.map moneyJson).toArray

private def caseJson (op : String) (fields : List (String × Json)) : Json :=
  Json.mkObj (("op", Json.str op) :: fields)

private def allocateCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let (amt, ws) ← match i with
    | 0 => pure ((100 : Int), ([] : List Nat))
    | 1 => pure (100, [0, 0, 0])
    | 2 => pure (0, [1, 2, 3])
    | 3 => pure (-(10 : Int) ^ 30 - 7, [1, 0, 2, 0])
    | 4 => pure (10, [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
    | _ => pure (← genAmount, ← genWeights)
  let m := mkMoney c amt
  pure <| caseJson "allocate"
    [("money", moneyJson m), ("weights", Json.arr (ws.map natJson).toArray),
     ("expected", optMoneyListJson (allocate? m ws))]

private def splitCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let (amt, k) ← match i with
    | 0 => pure ((100 : Int), 0)
    | 1 => pure (0, 5)
    | 2 => pure (-(2 : Int) ^ 70 - 1, 7)
    | 3 => pure (2, 5)
    | _ => pure (← genAmount, ← range 0 40)
  let m := mkMoney c amt
  pure <| caseJson "split"
    [("money", moneyJson m), ("k", natJson k), ("expected", optMoneyListJson (split? m k))]

private def divCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let mode ← genMode
  let (amt, d) ← match i with
    | 0 => pure ((5 : Int), 0)
    | 1 => pure (0, 7)
    | 2 => pure (-25, 10)
    | 3 => pure ((2 : Int) ^ 80 + 1, 2)
    | _ => pure (← genAmount, ← genDivisor)
  let m := mkMoney c amt
  pure <| caseJson "div"
    [("money", moneyJson m), ("d", natJson d), ("mode", modeJson mode),
     ("expected", optMoneyJson (div? m d mode))]

private def mulDivCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let mode ← genMode
  let (amt, num, den) ← match i with
    | 0 => pure ((10000 : Int), 17, 0)
    | 1 => pure (10000, 0, 31)
    | 2 => pure (-10000, 17, 31)
    | 3 => pure (-(3 : Int) ^ 50, 2 ^ 70, 3)
    | _ => pure (← genAmount, ← genDivisor, ← genDivisor)
  let m := mkMoney c amt
  pure <| caseJson "mulDiv"
    [("money", moneyJson m), ("num", natJson num), ("den", natJson den),
     ("mode", modeJson mode), ("expected", optMoneyJson (mulDiv? m num den mode))]

private def percentCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let mode ← genMode
  let (amt, mantissa, exponent) ← match i with
    | 0 => pure ((200 : Int), 825, 2)
    | 1 => pure (-200, 825, 2)
    | 2 => pure (12345, 0, 3)
    | 3 => pure (-(10 : Int) ^ 25, 100, 0)
    | _ => pure (← genAmount, ← range 0 1000000, ← range 0 6)
  let m := mkMoney c amt
  pure <| caseJson "percent"
    [("money", moneyJson m), ("mantissa", natJson mantissa), ("exponent", natJson exponent),
     ("mode", modeJson mode), ("expected", moneyJson (percent m (mkRate mantissa exponent) mode))]

private def binaryCase (op : String) (f : TaggedMoney → TaggedMoney → Option TaggedMoney)
    (i : Nat) : Gen Json := do
  let a ← genMoney
  let b ← match i with
    | 0 => pure (mkMoney (otherCurrency a.currency) (← genAmount))
    | 1 => pure (mkMoney a.currency 0)
    | 2 => pure (mkMoney a.currency (-(2 : Int) ^ 90))
    | _ =>
      let c := if ← chance 20 then otherCurrency a.currency else a.currency
      pure (mkMoney c (← genAmount))
  pure <| caseJson op [("a", moneyJson a), ("b", moneyJson b), ("expected", optMoneyJson (f a b))]

private def totalCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let len ← match i with
    | 0 => pure 0
    | _ => range 1 12
  let mismatchAt ← match i with
    | 0 | 1 => pure none
    | 2 => pure (some (len - 1))
    | _ => do
      let pos ← below len
      pure (if ← chance 20 then some pos else none)
  let mut items : Array TaggedMoney := #[]
  for j in [0:len] do
    let ic := if mismatchAt = some j then otherCurrency c else c
    items := items.push (mkMoney ic (← genAmount))
  pure <| caseJson "total"
    [("currency", currencyJson c), ("items", Json.arr (items.map moneyJson)),
     ("expected", optMoneyJson (total? c items.toList))]

private def formatCase (i : Nat) : Gen Json := do
  let c ← genCurrency
  let amt ← match i with
    | 0 => pure 0
    | 1 => pure (-5)
    | 2 => pure (-(10 : Int) ^ 30 - 1)
    | _ => genAmount
  let m := mkMoney c amt
  pure <| caseJson "format" [("money", moneyJson m), ("expected", Json.str (format m))]

private def genCase (op : String) (i : Nat) : Gen Json :=
  match op with
  | "add" => binaryCase "add" add? i
  | "sub" => binaryCase "sub" sub? i
  | "allocate" => allocateCase i
  | "split" => splitCase i
  | "div" => divCase i
  | "mulDiv" => mulDivCase i
  | "percent" => percentCase i
  | "total" => totalCase i
  | _ => formatCase i

private def genAll (perOp : Nat) : Gen (Array Json) := do
  let mut out : Array Json := Array.mkEmpty (perOp * ops.length)
  for op in ops do
    for i in [0:perOp] do
      out := out.push (← genCase op i)
  pure out

private structure Options where
  seed : Option Nat := none
  perOp : Nat := defaultPerOp
  output : Option String := none

private def parseArgs : Options → List String → Except String Options
  | o, [] => .ok o
  | o, "--seed" :: v :: rest =>
    match v.toNat? with
    | some n => parseArgs { o with seed := some n } rest
    | none => .error s!"invalid --seed value: {v}"
  | o, "--per-op" :: v :: rest =>
    match v.toNat? with
    | some n => if n = 0 then .error "--per-op must be positive" else
        parseArgs { o with perOp := n } rest
    | none => .error s!"invalid --per-op value: {v}"
  | o, path :: rest =>
    if path.startsWith "--" then .error s!"unknown option: {path}" else
    match o.output with
    | none => parseArgs { o with output := some path } rest
    | some _ => .error s!"unexpected argument: {path}"

def main (args : List String) : IO UInt32 := do
  match parseArgs {} args with
  | .error msg =>
    IO.eprintln s!"leancents_diffgen: {msg}"
    IO.eprintln "usage: leancents_diffgen [--seed N] [--per-op N] OUTPUT"
    pure 2
  | .ok o =>
    let some output := o.output
      | IO.eprintln "usage: leancents_diffgen [--seed N] [--per-op N] OUTPUT"; pure 2
    let envSeed ← IO.getEnv "LEANCENTS_DIFF_SEED"
    let seed ← match o.seed, envSeed with
      | some s, _ => pure s
      | none, some v =>
        match v.toNat? with
        | some s => pure s
        | none => IO.eprintln s!"invalid LEANCENTS_DIFF_SEED: {v}"; return 2
      | none, none => pure defaultSeed
    let cases := (genAll o.perOp).run' (UInt64.ofNat seed)
    let counts := Json.mkObj (ops.map fun op => (op, Json.num o.perOp))
    let doc := Json.mkObj
      [("seed", Json.str (toString seed)), ("perOp", Json.num o.perOp), ("counts", counts),
       ("cases", Json.arr cases)]
    IO.FS.writeFile output (doc.compress ++ "\n")
    IO.println s!"wrote {cases.size} differential cases ({ops.length} operations x {o.perOp}, seed {seed}) to {output}"
    pure 0
