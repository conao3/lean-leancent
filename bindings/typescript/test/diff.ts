// Random differential runner: `node test/diff.ts CASES.json` (see `make test-diff`).
import { readFileSync } from "node:fs"
import {
  add,
  allocate,
  currencyCode,
  currencyDecimals,
  div,
  format,
  mkMoney,
  mkRate,
  mulDiv,
  neg,
  percent,
  split,
  sub,
  total,
  zero,
} from "../src/index.ts"
import type { CurrencyType, RoundingModeType, TaggedMoneyType } from "../src/index.ts"

const OPS = ["add", "allocate", "currencyCode", "currencyDecimals", "div", "format", "mulDiv", "neg", "percent", "split", "sub", "total", "zero"]

type MoneyJson = [string, string]
type Case = Record<string, unknown> & { op: string; expected: unknown }

const path = process.argv[2]
if (!path) {
  console.error("usage: node test/diff.ts CASES.json")
  process.exit(2)
}
const doc = JSON.parse(readFileSync(path, "utf8")) as {
  seed: string
  perOp: number
  counts: Record<string, number>
  cases: Case[]
}

function fail(msg: string): never {
  console.error(`TypeScript differential: ${msg}`)
  process.exit(1)
}

if (JSON.stringify(Object.keys(doc.counts).sort()) !== JSON.stringify(OPS)) {
  fail(`unexpected operations ${JSON.stringify(Object.keys(doc.counts))}`)
}
const seen: Record<string, number> = Object.fromEntries(OPS.map((op) => [op, 0]))
for (const tc of doc.cases) {
  if (!(tc.op in seen)) fail(`unknown operation ${tc.op}`)
  seen[tc.op]++
}
for (const op of OPS) {
  if (doc.counts[op] !== doc.perOp || seen[op] !== doc.perOp) {
    fail(`count mismatch for ${op}: declared ${doc.counts[op]}, found ${seen[op]}, perOp ${doc.perOp}`)
  }
}
if (doc.cases.length === 0 || doc.cases.length !== OPS.length * doc.perOp) {
  fail(`case count ${doc.cases.length} does not match ${OPS.length} x ${doc.perOp}`)
}

const money = ([c, a]: MoneyJson): TaggedMoneyType => mkMoney(c as CurrencyType, BigInt(a))
const show = (m: TaggedMoneyType): MoneyJson => [m.currency, m.amount.toString()]
const showOpt = (m: TaggedMoneyType | null): MoneyJson | null => (m === null ? null : show(m))
const showList = (ms: TaggedMoneyType[] | null): MoneyJson[] | null =>
  ms === null ? null : ms.map(show)
const nat = (s: unknown): bigint => BigInt(s as string)
const mode = (s: unknown): RoundingModeType => s as RoundingModeType

function run(tc: Case): unknown {
  switch (tc.op) {
    case "add":
      return showOpt(add(money(tc.a as MoneyJson), money(tc.b as MoneyJson)))
    case "sub":
      return showOpt(sub(money(tc.a as MoneyJson), money(tc.b as MoneyJson)))
    case "allocate":
      return showList(allocate(money(tc.money as MoneyJson), (tc.weights as string[]).map(nat)))
    case "split":
      return showList(split(money(tc.money as MoneyJson), nat(tc.k)))
    case "div":
      return showOpt(div(money(tc.money as MoneyJson), nat(tc.d), mode(tc.mode)))
    case "mulDiv":
      return showOpt(
        mulDiv(money(tc.money as MoneyJson), nat(tc.num), nat(tc.den), mode(tc.mode)),
      )
    case "percent":
      return show(
        percent(money(tc.money as MoneyJson), mkRate(nat(tc.mantissa), nat(tc.exponent)), mode(tc.mode)),
      )
    case "total":
      return showOpt(total(tc.currency as CurrencyType, (tc.items as MoneyJson[]).map(money)))
    case "format":
      return format(money(tc.money as MoneyJson))
    case "neg":
      return show(neg(money(tc.money as MoneyJson)))
    case "zero":
      return show(zero(tc.currency as CurrencyType))
    case "currencyCode":
      return currencyCode(tc.currency as CurrencyType)
    case "currencyDecimals":
      return currencyDecimals(tc.currency as CurrencyType).toString()
    default:
      return fail(`unknown operation ${tc.op}`)
  }
}

let mismatches = 0
doc.cases.forEach((tc, i) => {
  const got = JSON.stringify(run(tc))
  const want = JSON.stringify(tc.expected)
  if (got !== want) {
    mismatches++
    if (mismatches <= 10) console.error(`case ${i} (${tc.op}): expected ${want}, got ${got}`)
  }
})
if (mismatches > 0) fail(`${mismatches}/${doc.cases.length} cases differ from Lean`)
console.log(
  `TypeScript: ${doc.cases.length}/${doc.cases.length} differential cases match Lean (seed ${doc.seed}, ${OPS.length} operations x ${doc.perOp})`,
)
