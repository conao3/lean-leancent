import {
  add,
  allocate,
  currencyDecimals,
  div,
  mkMoney,
  mulDiv,
  split,
  sub,
  type CurrencyType,
  type RoundingModeType,
} from "leancent"

export type Currency = CurrencyType
export type Rounding = RoundingModeType
export type InputError = "empty" | "format" | "decimals" | "size" | "range" | "zero" | "currency"
export type Parsed<T> = { value: T } | { error: InputError }

export const MAX_PARTS = 50
export const MAX_DAYS = 100_000
const MAX_DIGITS = 30
const symbols: Record<Currency, string> = { USD: "$", JPY: "¥" }
const otherSymbols: Record<Currency, RegExp> = { USD: /[¥円]/, JPY: /\$/ }
export const decimalsOf = (currency: Currency) => Number(currencyDecimals(currency))

/** Read a decimal number without going through a floating-point value. */
function parseDecimal(input: string): Parsed<{ digits: bigint; scale: number }> {
  const text = input
    .normalize("NFKC")
    .replaceAll(/[\s$¥円]/g, "")
    .replace(/^[\u2212\u30fc]/, "-")
  if (text === "") return { error: "empty" }
  // A comma only groups thousands. Dropping any comma would read "1,5" as 15.
  if (text.includes(",") && !/^[+-]?\d{1,3}(?:,\d{3})+(?:\.\d*)?$/.test(text))
    return { error: "format" }
  const match = /^([+-]?)(\d*)(?:\.(\d*))?$/.exec(text.replaceAll(",", ""))
  const [, sign, whole = "", fraction = ""] = match ?? []
  if (match === null || whole + fraction === "") return { error: "format" }
  if (whole.length + fraction.length > MAX_DIGITS) return { error: "size" }
  const digits = BigInt(whole + fraction)
  return { value: { digits: sign === "-" ? -digits : digits, scale: fraction.length } }
}

/** An amount in cents or yen. */
export function parseAmount(input: string, currency: Currency): Parsed<bigint> {
  if (otherSymbols[currency].test(input.normalize("NFKC"))) return { error: "currency" }
  const parsed = parseDecimal(input)
  if ("error" in parsed) return parsed
  const { digits, scale } = parsed.value
  const decimals = decimalsOf(currency)
  if (scale <= decimals) return { value: digits * 10n ** BigInt(decimals - scale) }
  const extra = 10n ** BigInt(scale - decimals)
  return digits % extra === 0n ? { value: digits / extra } : { error: "decimals" }
}

export function parseCount(input: string, max: number, min = 1): Parsed<bigint> {
  const parsed = parseDecimal(input)
  if ("error" in parsed) return parsed
  const { digits, scale } = parsed.value
  if (scale > 0) return { error: "format" }
  if (digits < min || digits > max) return { error: "range" }
  return { value: digits }
}

/** Weights as whole numbers in the same ratio, so 33.3 and 66.7 become 333 and 667. */
export function parseWeights(inputs: readonly string[]): {
  weights: bigint[] | null
  errors: (InputError | null)[]
} {
  const parsed = inputs.map(parseDecimal)
  const errors = parsed.map((item) =>
    "error" in item ? item.error : item.value.digits < 0n ? "range" : null,
  )
  const values = parsed.flatMap((item) => ("value" in item ? [item.value] : []))
  if (errors.some((error) => error !== null)) return { weights: null, errors }
  const scale = Math.max(...values.map((value) => value.scale))
  const weights = values.map(({ digits, scale: own }) => digits * 10n ** BigInt(scale - own))
  if (weights.every((weight) => weight === 0n))
    return { weights: null, errors: errors.map(() => "zero") }
  return { weights, errors }
}

export type Share = {
  amount: bigint
  /** The unrounded share is `exact[0] / exact[1]` minor units. */
  exact: [bigint, bigint]
  /** What rounding this share alone would give. */
  alone: bigint
}
export type Allocation = { shares: Share[]; total: bigint; aloneTotal: bigint }

const sum = (values: bigint[]) => values.reduce((a, b) => a + b, 0n)

function required<T>(value: T | null): T {
  if (value === null) throw Error("leancent rejected an input that was already checked")
  return value
}

function describe(currency: Currency, amount: bigint, amounts: bigint[], weights: bigint[]) {
  const all = sum(weights)
  const money = mkMoney(currency, amount)
  const shares = weights.map((weight, i): Share => ({
    amount: amounts[i] ?? 0n,
    exact: [amount * weight, all],
    alone: required(mulDiv(money, weight, all, "halfUp")).amount,
  }))
  return { shares, total: sum(amounts), aloneTotal: sum(shares.map((share) => share.alone)) }
}

export function splitEvenly(currency: Currency, amount: bigint, people: bigint): Allocation {
  const parts = required(split(mkMoney(currency, amount), people))
  return describe(
    currency,
    amount,
    parts.map((part) => part.amount),
    parts.map(() => 1n),
  )
}

export function splitByWeight(currency: Currency, amount: bigint, weights: bigint[]): Allocation {
  const parts = required(allocate(mkMoney(currency, amount), weights))
  return describe(
    currency,
    amount,
    parts.map((part) => part.amount),
    weights,
  )
}

export type Proration = { used: bigint; rest: bigint; rate: bigint; rateFirst: bigint }

export function prorate(
  currency: Currency,
  amount: bigint,
  days: bigint,
  period: bigint,
  rounding: Rounding,
): Proration {
  const money = mkMoney(currency, amount)
  const used = required(mulDiv(money, days, period, rounding))
  const rate = required(div(money, period, rounding)).amount
  return {
    used: used.amount,
    rest: required(sub(money, used)).amount,
    rate,
    rateFirst: rate * days,
  }
}

/** The sum, or null when the currencies differ. */
export const addAmounts = (a: [Currency, bigint], b: [Currency, bigint]) =>
  add(mkMoney(...a), mkMoney(...b))

const group = (digits: string) => digits.replaceAll(/\B(?=(\d{3})+$)/g, ",")

export function formatAmount(amount: bigint, currency: Currency): string {
  const decimals = decimalsOf(currency)
  const digits = String(amount < 0n ? -amount : amount).padStart(decimals + 1, "0")
  const cut = digits.length - decimals
  const fraction = decimals > 0 ? `.${digits.slice(cut)}` : ""
  return `${amount < 0n ? "-" : ""}${symbols[currency]}${group(digits.slice(0, cut))}${fraction}`
}

/** The amount with three more digits, cut off with an ellipsis when it goes on. */
export function formatExact([num, den]: [bigint, bigint], currency: Currency): string {
  const scaled = (num < 0n ? -num : num) * 1000n
  const digits = scaled / den
  const units = formatAmount((num < 0n ? -1n : 1n) * (digits / 1000n), currency)
  const rest = String(digits % 1000n).padStart(3, "0")
  const endless = scaled % den !== 0n
  const tail = endless ? `${rest}…` : rest.replace(/0+$/, "")
  if (tail === "") return units
  const sign = num < 0n && digits < 1000n ? "-" : ""
  return `${sign}${units}${decimalsOf(currency) === 0 ? "." : ""}${tail}`
}
