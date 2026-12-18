import * as lc from "../src/generated/leancents.ts"

const total = lc.usd(10n)
const shares = lc.allocateQ(total, [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n])!
console.log(
  "allocate $0.10 by [1..1, 91]:",
  shares.map((s) => lc.format(s)),
)

const taxEven = lc.percent(lc.usd(200n), lc.mkRate(825n, 2n), "halfEven")
const taxUp = lc.percent(lc.usd(200n), lc.mkRate(825n, 2n), "halfUp")
console.log("8.25% of $2.00:", { halfEven: lc.format(taxEven), halfUp: lc.format(taxUp) })
