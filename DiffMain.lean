import Lean.Data.Json
import Leancent

/-!
Deterministic random differential cases for the generated bindings.

`lake exe leancent_diffgen [--seed N] [--per-op N] OUTPUT` writes random inputs together with
the outputs of `Leancent.Bindings` as JSON. The seed defaults to `defaultSeed`; the
`LEANCENT_DIFF_SEED` environment variable overrides it, and `--seed` overrides both. Seeds are
truncated to `UInt64`, and the effective `UInt64` seed is recorded in the JSON `"seed"` field.
-/

open Lean (Json)
open Leancent
open Leancent.Bindings

private def defaultSeed : Nat := 20261220

private def defaultPerOp : Nat := 100

private def ops : List String :=
  ["add", "allocate", "currencyCode", "currencyDecimals", "div", "format",
   "mulDiv", "neg", "percent", "split", "sub", "total", "zero"]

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

private def chance (pct : Nat) : Gen Bool := do
  pure ((← below 100) < pct)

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
  match ← below 11 with
  | 0 => pure 0
  | 1 => range 1 1000
  | 2 => range 127 129
  | 3 => pure (2 ^ 31 + (← range 0 2) - 1)
  | 4 => pure (2 ^ 32 + (← range 0 2) - 1)
  | 5 => pure (2 ^ 53 + (← range 0 2) - 1)
  | 6 => pure (2 ^ 63 + (← range 0 4) - 2)
  | 7 => pure (2 ^ 64 + (← range 0 2) - 1)
  | 8 => range 1 1000000000000
  | 9 => wide 2
  | _ => wide 3

private def genSign (n : Nat) : Gen Int := do
  pure (if (← below 2) = 0 then (n : Int) else -(n : Int))

private def genAmount : Gen Int := do
  genSign (← genMagnitude)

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

private def genQuotientForTie : Gen Nat := do
  let base ← genMagnitude
  let parity ← below 2
  pure (2 * base + parity)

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
    | 4 => pure ((2 : Int) ^ 64 + 3, 257)
    | _ =>
      let k ← if ← chance 25 then range 100 512 else range 0 40
      pure (← genAmount, k)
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
    | _ =>
      if ← chance 30 then
        let h ← range 1 1000000
        let d := 2 * h
        let q ← genQuotientForTie
        let amt ← genSign (q * d + h)
        pure (amt, d)
      else
        pure (← genAmount, ← genDivisor)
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
    | _ =>
      if ← chance 30 then
        let k ← range 0 5000
        let num := 2 * k + 1
        let h ← range 1 5000
        let den := 2 * h * num
        let q ← genQuotientForTie
        let amt ← genSign (2 * h * q + h)
        pure (amt, num, den)
      else
        pure (← genAmount, ← genDivisor, ← genDivisor)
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
    | _ =>
      if ← chance 30 then
        let exponent ← range 0 6
        let halfDen := 50 * 10 ^ exponent
        let q ← genQuotientForTie
        let amt ← genSign (2 * q + 1)
        pure (amt, halfDen, exponent)
      else
        pure (← genAmount, ← range 0 1000000, ← range 0 6)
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

private def negCase (i : Nat) : Gen Json := do
  let c := if i % 2 = 0 then Currency.USD else Currency.JPY
  let amt ← match i with
    | 0 | 1 => pure 0
    | 2 => pure (2 ^ 53 + 1)
    | 3 => pure (-(2 : Int) ^ 64 - 1)
    | _ => genAmount
  let m := mkMoney c amt
  pure <| caseJson "neg" [("money", moneyJson m), ("expected", moneyJson (neg m))]

private def zeroCase (i : Nat) : Gen Json := do
  let c ← match i with
    | 0 => pure Currency.USD
    | 1 => pure Currency.JPY
    | _ => genCurrency
  pure <| caseJson "zero" [("currency", currencyJson c), ("expected", moneyJson (zero c))]

private def currencyCodeCase (i : Nat) : Gen Json := do
  let c ← match i with
    | 0 => pure Currency.USD
    | 1 => pure Currency.JPY
    | _ => genCurrency
  pure <| caseJson "currencyCode" [("currency", currencyJson c), ("expected", Json.str (currencyCode c))]

private def currencyDecimalsCase (i : Nat) : Gen Json := do
  let c ← match i with
    | 0 => pure Currency.USD
    | 1 => pure Currency.JPY
    | _ => genCurrency
  pure <| caseJson "currencyDecimals" [("currency", currencyJson c), ("expected", natJson (currencyDecimals c))]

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
    | 3 => pure (100)
    | _ => genAmount
  let m := mkMoney c amt
  pure <| caseJson "format" [("money", moneyJson m), ("expected", Json.str (format m))]

private def genCase (op : String) (i : Nat) : Gen Json :=
  match op with
  | "add" => binaryCase "add" add? i
  | "sub" => binaryCase "sub" sub? i
  | "allocate" => allocateCase i
  | "currencyCode" => currencyCodeCase i
  | "currencyDecimals" => currencyDecimalsCase i
  | "split" => splitCase i
  | "div" => divCase i
  | "mulDiv" => mulDivCase i
  | "neg" => negCase i
  | "percent" => percentCase i
  | "total" => totalCase i
  | "zero" => zeroCase i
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
  | _, ["--seed"] => .error "missing value for --seed"
  | _, ["--per-op"] => .error "missing value for --per-op"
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
    IO.eprintln s!"leancent_diffgen: {msg}"
    IO.eprintln "usage: leancent_diffgen [--seed N] [--per-op N] OUTPUT"
    pure 2
  | .ok o =>
    let some output := o.output
      | IO.eprintln "usage: leancent_diffgen [--seed N] [--per-op N] OUTPUT"; pure 2
    let envSeed ← IO.getEnv "LEANCENT_DIFF_SEED"
    let rawSeed ← match o.seed, envSeed with
      | some s, _ => pure s
      | none, some v =>
        match v.toNat? with
        | some s => pure s
        | none => IO.eprintln s!"invalid LEANCENT_DIFF_SEED: {v}"; return 2
      | none, none => pure defaultSeed
    let seed64 : UInt64 := UInt64.ofNat rawSeed
    let effectiveSeed : Nat := seed64.toNat
    let cases := (genAll o.perOp).run' seed64
    let counts := Json.mkObj (ops.map fun op => (op, Json.num o.perOp))
    let doc := Json.mkObj
      [("seed", Json.str (toString effectiveSeed)), ("perOp", Json.num o.perOp), ("counts", counts),
       ("cases", Json.arr cases)]
    IO.FS.writeFile output (doc.compress ++ "\n")
    IO.println s!"wrote {cases.size} differential cases ({ops.length} operations x {o.perOp}, seed {effectiveSeed}) to {output}"
    pure 0
