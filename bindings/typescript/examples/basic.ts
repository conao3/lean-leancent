import { allocate, format, mkRate, percent, split, usd } from "../src/index.ts"

const parts = split(usd(10000n), 3n)
if (parts === null) {
  throw new Error("unexpected null split")
}
console.log("split $100.00 three ways:", parts.map(format))

const tenCents = usd(10n)
const weights = [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n]
const shares = allocate(tenCents, weights)
if (shares === null) {
  throw new Error("unexpected null allocation")
}
console.log("allocate $0.10 by [1..1, 91]:", shares.map(format))

const twoDollars = usd(200n)
const taxRate = mkRate(825n, 2n)
const taxEven = percent(twoDollars, taxRate, "halfEven")
const taxUp = percent(twoDollars, taxRate, "halfUp")
console.log("8.25% of $2.00:", { halfEven: format(taxEven), halfUp: format(taxUp) })
