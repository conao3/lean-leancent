import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { describe, it } from "node:test"
import {
  Currency,
  Rate,
  RoundingMode,
  TaggedMoney,
  add,
  allocate,
  currencyCode,
  currencyDecimals,
  div,
  format,
  jpy,
  mkMoney,
  mkRate,
  mulDiv,
  neg,
  percent,
  split,
  sub,
  total,
  usd,
  zero,
} from "../src/index.ts"
import type { CurrencyType, RoundingModeType } from "../src/index.ts"

const fixtures = JSON.parse(
  readFileSync(new URL("../../parity-cases.json", import.meta.url), "utf8"),
)

const EXPECTED_CATEGORIES = [
  "allocate",
  "arithmetic",
  "div",
  "format",
  "mulDiv",
  "percent",
  "split",
  "total",
]

const EXPECTED_COUNTS: Record<string, number> = {
  allocate: 14,
  arithmetic: 6,
  div: 12,
  format: 12,
  mulDiv: 14,
  percent: 13,
  split: 5,
  total: 5,
}

describe("leancent TypeScript bindings (public API parity)", () => {
  it("fixture covers exact expected categories, counts, and unique cases", () => {
    assert.deepEqual(Object.keys(fixtures).sort(), EXPECTED_CATEGORIES)
    let sum = 0
    for (const cat of EXPECTED_CATEGORIES) {
      const list = fixtures[cat]
      assert.equal(list.length, EXPECTED_COUNTS[cat], `count mismatch for ${cat}`)
      sum += list.length
      const keys = list.map((tc: Record<string, unknown>) =>
        typeof tc.name === "string" ? tc.name : JSON.stringify(tc),
      )
      assert.equal(new Set(keys).size, keys.length, `duplicate case in ${cat}`)
    }
    assert.equal(sum, 81)
  })

  it("covers constructors, zero, neg, currencyCode, and currencyDecimals", () => {
    assert.equal(currencyCode("USD"), "USD")
    assert.equal(currencyCode("JPY"), "JPY")
    assert.equal(currencyDecimals("USD"), 2n)
    assert.equal(currencyDecimals("JPY"), 0n)
    assert.deepEqual(zero("USD"), usd(0n))
    assert.deepEqual(zero("JPY"), jpy(0n))
    assert.deepEqual(mkMoney("USD", 1234n), usd(1234n))
    assert.deepEqual(mkMoney("JPY", -500n), jpy(-500n))
    assert.deepEqual(neg(usd(1234n)), usd(-1234n))
    assert.deepEqual(neg(jpy(-500n)), jpy(500n))
    assert.deepEqual(neg(zero("USD")), zero("USD"))
    assert.ok(!("issues" in RoundingMode["~standard"].validate("halfEven")))
  })

  for (const tc of fixtures.allocate) {
    it(`allocate: ${tc.name}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      const res = allocate(
        m,
        tc.weights.map((w: string) => BigInt(w)),
      )
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.notEqual(res, null)
        assert.deepEqual(
          res!.map((p) => p.amount.toString()),
          tc.expected,
        )
        assert.ok(res!.every((p) => p.currency === tc.currency))
      }
    })
  }

  for (const tc of fixtures.split) {
    it(`split: ${tc.name}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      const res = split(m, BigInt(tc.k))
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.notEqual(res, null)
        assert.deepEqual(
          res!.map((p) => p.amount.toString()),
          tc.expected,
        )
        assert.ok(res!.every((p) => p.currency === tc.currency))
      }
    })
  }

  for (const tc of fixtures.div) {
    it(`div: ${tc.name}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      const res = div(m, BigInt(tc.d), tc.mode as RoundingModeType)
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.equal(res?.currency, tc.currency)
        assert.equal(res?.amount.toString(), tc.expected)
      }
    })
  }

  for (const tc of fixtures.mulDiv) {
    it(`mulDiv: ${tc.name}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      const res = mulDiv(m, BigInt(tc.num), BigInt(tc.den), tc.mode as RoundingModeType)
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.equal(res?.currency, tc.currency)
        assert.equal(res?.amount.toString(), tc.expected)
      }
    })
  }

  for (const tc of fixtures.percent) {
    it(`percent: ${tc.name}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      const r = mkRate(BigInt(tc.mantissa), BigInt(tc.exponent))
      const res = percent(m, r, tc.mode as RoundingModeType)
      assert.equal(res.currency, tc.currency)
      assert.equal(res.amount.toString(), tc.expected)
    })
  }

  for (const tc of fixtures.arithmetic) {
    it(`arithmetic: ${tc.op} ${tc.a[0]} ${tc.a[1]} / ${tc.b[0]} ${tc.b[1]}`, () => {
      const a = mkMoney(tc.a[0] as CurrencyType, BigInt(tc.a[1]))
      const b = mkMoney(tc.b[0] as CurrencyType, BigInt(tc.b[1]))
      const res = tc.op === "add" ? add(a, b) : sub(a, b)
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.equal(res?.currency, tc.expected[0])
        assert.equal(res?.amount.toString(), tc.expected[1])
      }
    })
  }

  for (const tc of fixtures.total) {
    it(`total: ${tc.currency} (${tc.items.length} items)`, () => {
      const items = tc.items.map(([c, amt]: [string, string]) =>
        mkMoney(c as CurrencyType, BigInt(amt)),
      )
      const res = total(tc.currency as CurrencyType, items)
      if (tc.expected === null) {
        assert.equal(res, null)
      } else {
        assert.equal(res?.currency, tc.currency)
        assert.equal(res?.amount.toString(), tc.expected)
      }
    })
  }

  for (const tc of fixtures.format) {
    it(`format: ${tc.currency} ${tc.amount}`, () => {
      const m = mkMoney(tc.currency as CurrencyType, BigInt(tc.amount))
      assert.equal(format(m), tc.expected)
    })
  }
})

describe("leancent TypeScript boundary and compositional invariant checks", () => {
  it("rejects unsafe JS numbers, NaN, Infinity, floats, unknown currency, and negative Nat", () => {
    const badCur = Currency["~standard"].validate("EUR" as never)
    assert.ok("issues" in badCur && badCur.issues && badCur.issues.length > 0)

    for (const badNum of [
      Number.MAX_SAFE_INTEGER + 1,
      Number.MIN_SAFE_INTEGER - 1,
      Number.NaN,
      Number.POSITIVE_INFINITY,
      Number.NEGATIVE_INFINITY,
      12.5,
    ]) {
      assert.throws(() => usd(badNum))
      assert.throws(() => mkMoney("JPY", badNum))
      const res = TaggedMoney["~standard"].validate({ currency: "USD", amount: badNum })
      assert.ok("issues" in res && res.issues && res.issues.length > 0)
    }

    assert.deepEqual(usd(-0), { currency: "USD", amount: 0n })
    assert.equal(split(usd(100n), -0), null)

    const badRate = Rate["~standard"].validate({ mantissa: -1n, exponent: 2n })
    assert.ok("issues" in badRate && badRate.issues && badRate.issues.length > 0)
    assert.throws(() => mkRate(-1n, 2n))
    assert.throws(() => mkRate(825n, -1n))
    assert.throws(() => split(usd(100n), -1n))
    assert.throws(() => div(usd(100n), -1n, "halfEven"))
    assert.throws(() => mulDiv(usd(100n), -1n, 31n, "halfEven"))
    assert.throws(() => mulDiv(usd(100n), 17n, -1n, "halfEven"))
    assert.throws(() => allocate(usd(100n), [-1n, 2n]))
  })

  it("satisfies compositional invariants across currencies, signs, and >64-bit magnitudes", () => {
    const samples = [
      usd(0n),
      usd(10000n),
      usd(-99999n),
      jpy(1234567n),
      jpy(-100000000000000000000007n),
    ]
    for (const m of samples) {
      const c = m.currency
      assert.deepEqual(add(m, neg(m)), zero(c))
      assert.deepEqual(sub(m, m), zero(c))
      assert.deepEqual(neg(neg(m)), m)

      const parts = split(m, 7n)
      assert.ok(parts !== null)
      assert.deepEqual(total(c, parts), m)

      const shares = allocate(m, [3n, 0n, 5n, 2n])
      assert.ok(shares !== null)
      assert.deepEqual(total(c, shares), m)

      for (const mode of ["halfEven", "halfUp"] as const) {
        const p1 = percent(m, mkRate(85n, 1n), mode)
        const p2 = percent(m, mkRate(850n, 2n), mode)
        const md = mulDiv(m, 85n, 1000n, mode)
        assert.deepEqual(p1, p2)
        assert.deepEqual(p1, md)
      }
    }
  })
})

describe("leancent TypeScript stack-safe 4096-item regressions", () => {
  const N = 4096

  it("handles 4096 signed items in total and rejects late currency mismatch", () => {
    const items = Array.from({ length: N }, (_, i) =>
      usd(BigInt((i % 3 === 0 ? -1 : 1) * (i + 1))),
    )
    const expectedSum = items.reduce((acc, m) => acc + m.amount, 0n)
    const res = total("USD", items)
    assert.ok(res !== null)
    assert.equal(res.currency, "USD")
    assert.equal(res.amount, expectedSum)

    const lateMismatch = [...items.slice(0, -1), jpy(1n)]
    assert.equal(total("USD", lateMismatch), null)
  })

  it("handles 4096 mixed/zero weights and signed amount in allocate with exact order and total", () => {
    const ws = Array.from({ length: N }, (_, i) => BigInt(i % 7 === 0 ? 0 : (i % 5) + 1))
    const totalW = ws.reduce((acc, w) => acc + w, 0n)
    const shares = allocate(usd(-100000n), ws)
    assert.ok(shares !== null)
    assert.equal(shares.length, N)
    let rem = totalW
    for (let i = 0; i < N; i++) {
      const remNext = rem - ws[i]
      const expected = -((100000n * rem) / totalW - (100000n * remNext) / totalW)
      assert.equal(shares[i].currency, "USD")
      assert.equal(shares[i].amount, expected)
      if (ws[i] === 0n) assert.equal(shares[i].amount, 0n)
      rem = remNext
    }
    assert.deepEqual(total("USD", shares), { currency: "USD", amount: -100000n })
  })

  it("handles 4096-way signed split with exact order and total", () => {
    const parts = split(usd(-100000n), BigInt(N))
    assert.ok(parts !== null)
    assert.equal(parts.length, N)
    const q = -(100000n / BigInt(N))
    const r = Number(100000n % BigInt(N))
    for (let i = 0; i < N; i++) {
      assert.equal(parts[i].currency, "USD")
      assert.equal(parts[i].amount, i < r ? q - 1n : q)
    }
    assert.deepEqual(total("USD", parts), { currency: "USD", amount: -100000n })
  })

  it("prorates $100 x 17/31 to $54.84 rather than daily-rounded $54.91", () => {
    const prorated = mulDiv(usd(10000n), 17n, 31n, "halfEven")
    const daily = div(usd(10000n), 31n, "halfEven")
    assert.ok(prorated !== null && daily !== null)
    assert.equal(prorated.currency, "USD")
    assert.equal(prorated.amount, 5484n)
    assert.equal(daily.amount * 17n, 5491n)
    assert.notEqual(prorated.amount, daily.amount * 17n)
  })
})
