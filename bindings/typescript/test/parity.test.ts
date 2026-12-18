import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { describe, it } from "node:test"
import * as lc from "../src/generated/leancents.ts"
import type { LeanCents_Currency, LeanCents_RoundingMode } from "../src/generated/leancents.ts"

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
  allocate: 12,
  arithmetic: 4,
  div: 7,
  format: 4,
  mulDiv: 14,
  percent: 8,
  split: 5,
  total: 2,
}

describe("leancents TypeScript bindings (parity)", () => {
  it("fixture covers exact expected categories, counts, and unique cases", () => {
    assert.deepEqual(Object.keys(fixtures).sort(), EXPECTED_CATEGORIES)
    let total = 0
    for (const cat of EXPECTED_CATEGORIES) {
      const list = fixtures[cat]
      assert.equal(list.length, EXPECTED_COUNTS[cat], `count mismatch for ${cat}`)
      total += list.length
      const keys = list.map((tc: Record<string, unknown>) =>
        typeof tc.name === "string" ? tc.name : JSON.stringify(tc),
      )
      assert.equal(new Set(keys).size, keys.length, `duplicate case in ${cat}`)
    }
    assert.equal(total, 56)
  })

  for (const tc of fixtures.allocate) {
    it(`allocate: ${tc.name}`, () => {
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      const res = lc.allocateQ(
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
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      const res = lc.splitQ(m, BigInt(tc.k))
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
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      const res = lc.divQ(m, BigInt(tc.d), tc.mode as LeanCents_RoundingMode)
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
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      const res = lc.mulDivQ(m, BigInt(tc.num), BigInt(tc.den), tc.mode as LeanCents_RoundingMode)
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
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      const r = lc.mkRate(BigInt(tc.mantissa), BigInt(tc.exponent))
      const res = lc.percent(m, r, tc.mode as LeanCents_RoundingMode)
      assert.equal(res.currency, tc.currency)
      assert.equal(res.amount.toString(), tc.expected)
    })
  }

  for (const tc of fixtures.arithmetic) {
    it(`arithmetic: ${tc.op} ${tc.a[0]} ${tc.a[1]} / ${tc.b[0]} ${tc.b[1]}`, () => {
      const a = lc.mkMoney(tc.a[0] as LeanCents_Currency, BigInt(tc.a[1]))
      const b = lc.mkMoney(tc.b[0] as LeanCents_Currency, BigInt(tc.b[1]))
      const res = tc.op === "add" ? lc.addQ(a, b) : lc.subQ(a, b)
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
        lc.mkMoney(c as LeanCents_Currency, BigInt(amt)),
      )
      const res = lc.totalQ(tc.currency as LeanCents_Currency, items)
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
      const m = lc.mkMoney(tc.currency as LeanCents_Currency, BigInt(tc.amount))
      assert.equal(lc.format(m), tc.expected)
    })
  }
})

describe("leancents TypeScript boundary checks", () => {
  it("rejects unknown currency via Standard Schema", () => {
    const res = lc.LeanCents_Currency["~standard"].validate("EUR" as never)
    assert.ok("issues" in res && res.issues && res.issues.length > 0)
  })

  it("rejects negative Nat boundary (rate mantissa, split divisor, weights)", () => {
    const badRate = lc.LeanCents_Rate["~standard"].validate({ mantissa: -1n, exponent: 2n })
    assert.ok("issues" in badRate && badRate.issues && badRate.issues.length > 0)
    assert.throws(() => lc.splitQ(lc.usd(100n), -1n))
    assert.throws(() => lc.allocateQ(lc.usd(100n), [-1n, 2n]))
  })

  it("rejects non-integer / float amount at TaggedMoney schema boundary", () => {
    const badMoney = lc.LeanCents_TaggedMoney["~standard"].validate({
      currency: "USD",
      amount: 12.5,
    })
    assert.ok("issues" in badMoney && badMoney.issues && badMoney.issues.length > 0)
  })
})

describe("leancents TypeScript stack-safe 4096-item regressions", () => {
  const N = 4096

  it("handles 4096 signed items in total and rejects late currency mismatch", () => {
    const items = Array.from({ length: N }, (_, i) =>
      lc.usd(BigInt((i % 3 === 0 ? -1 : 1) * (i + 1))),
    )
    const expectedSum = items.reduce((acc, m) => acc + m.amount, 0n)
    const res = lc.totalQ("USD", items)
    assert.ok(res !== null)
    assert.equal(res.currency, "USD")
    assert.equal(res.amount, expectedSum)

    const lateMismatch = [...items.slice(0, -1), lc.jpy(1n)]
    assert.equal(lc.totalQ("USD", lateMismatch), null)
  })

  it("handles 4096 mixed/zero weights and signed amount in allocate with exact order and total", () => {
    const ws = Array.from({ length: N }, (_, i) => BigInt(i % 7 === 0 ? 0 : (i % 5) + 1))
    const totalW = ws.reduce((acc, w) => acc + w, 0n)
    const shares = lc.allocateQ(lc.usd(-100000n), ws)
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
    const tot = lc.totalQ("USD", shares)
    assert.deepEqual(tot, { currency: "USD", amount: -100000n })
  })

  it("handles 4096-way signed split with exact order and total", () => {
    const parts = lc.splitQ(lc.usd(-100000n), BigInt(N))
    assert.ok(parts !== null)
    assert.equal(parts.length, N)
    const q = -(100000n / BigInt(N))
    const r = Number(100000n % BigInt(N))
    for (let i = 0; i < N; i++) {
      assert.equal(parts[i].currency, "USD")
      assert.equal(parts[i].amount, i < r ? q - 1n : q)
    }
    assert.deepEqual(lc.totalQ("USD", parts), { currency: "USD", amount: -100000n })
  })

  it("prorates $100 x 17/31 to $54.84 rather than daily-rounded $54.91", () => {
    const prorated = lc.mulDivQ(lc.usd(10000n), 17n, 31n, "halfEven")
    const daily = lc.divQ(lc.usd(10000n), 31n, "halfEven")
    assert.ok(prorated !== null && daily !== null)
    assert.equal(prorated.currency, "USD")
    assert.equal(prorated.amount, 5484n)
    assert.equal(daily.amount * 17n, 5491n)
    assert.notEqual(prorated.amount, daily.amount * 17n)
  })
})
