import { Copy as CopyIcon, Plus, X } from "lucide-react"
import { useId, useState, type ReactNode } from "react"
import {
  Button,
  FieldError,
  Input,
  Label,
  Tab,
  TabList,
  TabPanel,
  Tabs,
  Text,
  TextField,
} from "react-aria-components"
import { MODES, type Copy, type Mode, type Preset } from "./copy.ts"
import {
  formatAmount,
  formatExact,
  MAX_DAYS,
  MAX_PARTS,
  parseAmount,
  parseCount,
  parseWeights,
  prorate,
  splitByWeight,
  splitEvenly,
  type Allocation,
  type Currency,
  type InputError,
  type Rounding,
  type Share,
} from "./money.ts"

export const button =
  "inline-flex items-center justify-center gap-1.5 rounded-md border border-line bg-card px-3 py-1.5 text-[0.9375rem] font-medium hover:border-accent disabled:opacity-50"
const field =
  "w-full rounded-md border border-line bg-paper px-3 py-2 text-base tabular-nums data-[invalid]:border-bad"
const select = "w-full rounded-md border border-line bg-paper px-3 py-2 text-base"

type Row = { id: number; name: string; weight: string }
type Form = {
  mode: Mode
  currency: Currency
  amount: string
  people: string
  rows: Row[]
  days: string
  period: string
  rounding: Rounding
}

const toRows = (weights: string[], names: string[] = []): Row[] =>
  weights.map((weight, id) => ({ id, name: names[id] ?? "", weight }))

/** The form after choosing an example. Fields of the other modes keep usable values. */
function apply(preset: Preset, form?: Form): Form {
  const base = form ?? {
    people: "3",
    rows: toRows(["50", "30", "20"]),
    days: "17",
    period: "31",
    rounding: "halfUp" as const,
  }
  const common = { ...base, currency: preset.currency, amount: preset.amount }
  if (preset.mode === "even") return { ...common, mode: "even", people: preset.people }
  if (preset.mode === "days")
    return { ...common, mode: "days", days: preset.days, period: preset.period }
  return { ...common, mode: "weight", rows: toRows(preset.weights, preset.names) }
}

export function NumberInput({
  label,
  value,
  onChange,
  error,
  hint,
  hideLabel = false,
  name,
}: {
  label: string
  value: string
  onChange: (value: string) => void
  error?: string | undefined
  hint?: string
  hideLabel?: boolean
  name?: string
}) {
  return (
    <TextField
      value={value}
      onChange={onChange}
      isInvalid={error !== undefined}
      className="min-w-0"
    >
      <Label className={hideLabel ? "sr-only" : "mb-1 block text-sm font-semibold"}>{label}</Label>
      <Input inputMode="decimal" autoComplete="off" data-field={name} className={field} />
      {hint !== undefined && (
        <Text slot="description" className="mt-1 block text-sm text-mute">
          {hint}
        </Text>
      )}
      <FieldError className="mt-1 block text-sm text-bad">{error}</FieldError>
    </TextField>
  )
}

export function CurrencySelect({
  t,
  label,
  value,
  onChange,
}: {
  t: Copy
  label: string
  value: Currency
  onChange: (value: Currency) => void
}) {
  const id = useId()
  return (
    <div>
      <label htmlFor={id} className="mb-1 block text-sm font-semibold">
        {label}
      </label>
      <select
        id={id}
        data-currency
        className={select}
        value={value}
        onChange={(event) => onChange(event.target.value === "JPY" ? "JPY" : "USD")}
      >
        {(["USD", "JPY"] as const).map((currency) => (
          <option key={currency} value={currency}>
            {t.currencies[currency]}
          </option>
        ))}
      </select>
    </div>
  )
}

function CopyTable({ t, text }: { t: Copy; text: string }) {
  const [done, setDone] = useState<{ text: string; ok: boolean } | null>(null)
  const current = done?.text === text ? done : null
  return (
    <Button
      data-copy
      className={button}
      onPress={() => {
        // The async function also turns a missing clipboard API into a rejection.
        const write = async () => navigator.clipboard.writeText(text)
        write().then(
          () => setDone({ text, ok: true }),
          () => setDone({ text, ok: false }),
        )
      }}
    >
      <CopyIcon size={16} aria-hidden />
      <span aria-live="polite">
        {current === null ? t.copy : current.ok ? t.copied : t.copyFailed}
      </span>
    </Button>
  )
}

function Code({ t, text }: { t: Copy; text: string }) {
  return (
    <details className="mt-4">
      <summary className="cursor-pointer text-[0.9375rem] font-medium">{t.code}</summary>
      <pre
        data-code
        data-scroll-x
        className="mt-2 overflow-x-auto rounded-md border border-line bg-paper p-3 font-mono text-sm leading-6"
      >
        {text}
      </pre>
    </details>
  )
}

const size = (amount: bigint) => (amount < 0n ? -amount : amount)
const money = (currency: Currency, amount: bigint) =>
  `${currency === "USD" ? "usd" : "jpy"}(${amount}n)`

/** Whether the share got a leftover cent on top of the rounded-down amount. */
const isExtra = ({ amount, exact: [num, den] }: Share) => amount !== num / den

function Shares({
  t,
  currency,
  allocation,
  names,
  code,
}: {
  t: Copy
  currency: Currency
  allocation: Allocation
  names: string[]
  code: string
}) {
  const { shares, total, aloneTotal } = allocation
  const cell = "px-3 py-2 text-right tabular-nums whitespace-nowrap"
  const difference = aloneTotal - total
  const show = (amount: bigint) => formatAmount(amount, currency)
  const table = [
    [t.columns.share, t.columns.amount],
    ...shares.map((share, i) => [names[i] ?? "", show(share.amount)]),
    [t.total, show(total)],
  ]
  return (
    <>
      <div data-scroll-x className="overflow-x-auto">
        <table className="w-full text-left text-[0.9375rem]">
          <thead className="border-b border-line text-sm text-mute">
            <tr>
              <th className="px-3 py-2 font-semibold">{t.columns.share}</th>
              <th className={`${cell} font-semibold`}>{t.columns.amount}</th>
              <th className={`${cell} font-semibold`}>{t.columns.exact}</th>
              <th className={`${cell} hidden font-semibold md:table-cell`}>{t.columns.alone}</th>
            </tr>
          </thead>
          <tbody>
            {shares.map((share, i) => (
              <tr key={i} data-share={share.amount.toString()} className="border-b border-line">
                <th className="min-w-20 px-3 py-2 font-normal">{names[i]}</th>
                <td className={`${cell} text-lg font-semibold`}>
                  {isExtra(share) && (
                    <span
                      data-extra
                      className="mr-2 rounded bg-good-bg px-1.5 py-0.5 text-sm font-medium text-good"
                    >
                      {share.amount < 0n ? "-1" : "+1"}
                    </span>
                  )}
                  {show(share.amount)}
                </td>
                <td className={`${cell} text-mute`}>{formatExact(share.exact, currency)}</td>
                <td className={`${cell} hidden text-mute md:table-cell`}>{show(share.alone)}</td>
              </tr>
            ))}
          </tbody>
          <tfoot>
            <tr className="font-semibold">
              <th className="px-3 py-2">{t.total}</th>
              <td data-total={total.toString()} className={`${cell} text-lg`}>
                {show(total)}
              </td>
              <td className={cell} />
              <td className={`${cell} hidden md:table-cell ${difference === 0n ? "" : "text-bad"}`}>
                {show(aloneTotal)}
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
      <div className="mt-4 space-y-1">
        <p className="font-semibold text-good">{t.exactTotal(show(total))}</p>
        {shares.some(isExtra) && <p>{t.extraNote(t.units[currency])}</p>}
        <p
          data-alone={difference.toString()}
          className={difference === 0n ? "text-mute" : "text-bad"}
        >
          {difference === 0n ? t.aloneSame : t.aloneOff(show(aloneTotal), show(size(difference)))}
        </p>
      </div>
      <div className="mt-4">
        <CopyTable t={t} text={table.map((row) => row.join("\t")).join("\n")} />
      </div>
      <Code t={t} text={code} />
    </>
  )
}

function Days({
  t,
  form,
  amount,
  days,
  period,
}: {
  t: Copy
  form: Form
  amount: bigint
  days: bigint
  period: bigint
}) {
  const { currency, rounding } = form
  const result = prorate(currency, amount, days, period, rounding)
  const show = (value: bigint) => formatAmount(value, currency)
  const difference = result.rateFirst - result.used
  return (
    <>
      <p className="text-mute">{t.used(String(days), String(period))}</p>
      <p data-total={result.used.toString()} className="text-4xl font-bold tabular-nums">
        {show(result.used)}
      </p>
      <p className="mt-2">
        {t.rest}: <span className="font-semibold tabular-nums">{show(result.rest)}</span>
      </p>
      <p
        data-alone={difference.toString()}
        className={`mt-4 ${difference === 0n ? "text-mute" : "text-bad"}`}
      >
        {t.rateFirst(show(result.rate), String(days), show(result.rateFirst))}{" "}
        {difference === 0n ? t.rateSame : t.rateOff(show(size(difference)))}
      </p>
      <Code
        t={t}
        text={`import { format, mulDiv, ${currency.toLowerCase()} } from "leancent"\n\nconst part = mulDiv(${money(currency, amount)}, ${days}n, ${period}n, "${rounding}")\nconsole.log(part && format(part))`}
      />
    </>
  )
}

export function Calculator({ t }: { t: Copy }) {
  const [form, setForm] = useState<Form>(() => {
    const [first] = t.presets
    if (first === undefined) throw Error("there are no examples")
    return apply(first)
  })
  const roundingId = useId()
  const set = (patch: Partial<Form>) => setForm((old) => ({ ...old, ...patch }))
  const setRow = (id: number, patch: Partial<Row>) =>
    set({ rows: form.rows.map((row) => (row.id === id ? { ...row, ...patch } : row)) })
  const message = (error: InputError) => t.errors[error]

  const { mode, currency } = form
  const amount = parseAmount(form.amount, currency)
  const people = parseCount(form.people, MAX_PARTS)
  const days = parseCount(form.days, MAX_DAYS, 0)
  const period = parseCount(form.period, MAX_DAYS)
  const weights = parseWeights(form.rows.map((row) => row.weight))
  const amountError = "error" in amount ? message(amount.error) : undefined
  const daysError = (parsed: typeof days) => ("error" in parsed ? t.daysRange(MAX_DAYS) : undefined)
  const rowName = (row: Row, i: number) =>
    row.name.trim() === "" ? t.person(i + 1) : row.name.trim()

  function result(): ReactNode {
    if ("error" in amount) return null
    if (mode === "even") {
      if ("error" in people) return null
      return (
        <Shares
          t={t}
          currency={currency}
          allocation={splitEvenly(currency, amount.value, people.value)}
          names={Array.from({ length: Number(people.value) }, (_, i) => t.person(i + 1))}
          code={`import { format, split, ${currency.toLowerCase()} } from "leancent"\n\nconst shares = split(${money(currency, amount.value)}, ${people.value}n)\nconsole.log(shares?.map(format))`}
        />
      )
    }
    if (mode === "weight") {
      if (weights.weights === null) return null
      const list = weights.weights.map((weight) => `${weight}n`).join(", ")
      return (
        <Shares
          t={t}
          currency={currency}
          allocation={splitByWeight(currency, amount.value, weights.weights)}
          names={form.rows.map(rowName)}
          code={`import { allocate, format, ${currency.toLowerCase()} } from "leancent"\n\nconst shares = allocate(${money(currency, amount.value)}, [${list}])\nconsole.log(shares?.map(format))`}
        />
      )
    }
    if ("error" in days || "error" in period) return null
    return <Days t={t} form={form} amount={amount.value} days={days.value} period={period.value} />
  }

  return (
    <section aria-label={t.tool}>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <span className="text-sm text-mute">{t.presetLabel}</span>
        {t.presets.map((preset, i) => (
          <Button
            key={preset.label}
            data-preset={i}
            className={button}
            onPress={() => setForm((old) => apply(preset, old))}
          >
            {preset.label}
          </Button>
        ))}
      </div>
      <div className="grid gap-6 lg:grid-cols-[2fr_3fr]">
        <Tabs
          selectedKey={mode}
          onSelectionChange={(key) => set({ mode: MODES.find((item) => item === key) ?? "even" })}
          className="self-start rounded-lg border border-line bg-card p-4 md:p-6"
        >
          <TabList
            aria-label={t.modeLabel}
            className="mb-5 flex flex-wrap gap-1 rounded-md bg-sunken p-1"
          >
            {MODES.map((item) => (
              <Tab
                key={item}
                id={item}
                className="flex-1 cursor-pointer rounded px-2 py-1.5 text-center text-[0.9375rem] font-medium whitespace-nowrap text-mute hover:text-ink data-[selected]:bg-card data-[selected]:text-ink data-[selected]:shadow-sm"
              >
                {t.modes[item]}
              </Tab>
            ))}
          </TabList>
          <div className="grid gap-4 md:grid-cols-[3fr_2fr]">
            <NumberInput
              name="amount"
              label={t.amount}
              value={form.amount}
              onChange={(value) => set({ amount: value })}
              error={amountError}
            />
            <CurrencySelect
              t={t}
              label={t.currency}
              value={currency}
              onChange={(value) => set({ currency: value })}
            />
          </div>
          <TabPanel id="even" className="mt-4">
            <NumberInput
              name="people"
              label={t.people}
              value={form.people}
              onChange={(value) => set({ people: value })}
              error={"error" in people ? t.peopleRange(MAX_PARTS) : undefined}
            />
          </TabPanel>
          <TabPanel id="weight" className="mt-4">
            <div className="grid grid-cols-[1fr_7rem_2.25rem] gap-2 text-sm font-semibold">
              <span>{t.name}</span>
              <span>{t.weight}</span>
            </div>
            <ul className="mt-1 space-y-2">
              {form.rows.map((row, i) => {
                const error = weights.errors[i]
                return (
                  <li key={row.id} className="grid grid-cols-[1fr_7rem_2.25rem] items-start gap-2">
                    <TextField
                      value={row.name}
                      onChange={(name) => setRow(row.id, { name })}
                      aria-label={`${t.name} ${i + 1}`}
                      className="min-w-0"
                    >
                      <Input placeholder={t.person(i + 1)} autoComplete="off" className={field} />
                    </TextField>
                    <NumberInput
                      name={`weight-${i}`}
                      hideLabel
                      label={`${t.weight} ${i + 1}`}
                      value={row.weight}
                      onChange={(weight) => setRow(row.id, { weight })}
                      error={error ? message(error) : undefined}
                    />
                    <Button
                      aria-label={t.remove(rowName(row, i))}
                      isDisabled={form.rows.length === 1}
                      className="grid h-[2.625rem] place-items-center rounded-md text-mute hover:text-bad disabled:opacity-40"
                      onPress={() => set({ rows: form.rows.filter((item) => item.id !== row.id) })}
                    >
                      <X size={18} aria-hidden />
                    </Button>
                  </li>
                )
              })}
            </ul>
            <p className="mt-2 text-sm text-mute">{t.weightHint}</p>
            <Button
              data-add
              isDisabled={form.rows.length >= MAX_PARTS}
              className={`${button} mt-3`}
              onPress={() => {
                const id = Math.max(...form.rows.map((row) => row.id)) + 1
                set({ rows: [...form.rows, { id, name: "", weight: "1" }] })
              }}
            >
              <Plus size={16} aria-hidden />
              {t.add}
            </Button>
          </TabPanel>
          <TabPanel id="days" className="mt-4 space-y-4">
            <div className="grid grid-cols-2 items-start gap-4">
              <NumberInput
                name="days"
                label={t.days}
                value={form.days}
                onChange={(value) => set({ days: value })}
                error={daysError(days)}
              />
              <NumberInput
                name="period"
                label={t.period}
                value={form.period}
                onChange={(value) => set({ period: value })}
                error={daysError(period)}
              />
            </div>
            <div>
              <label htmlFor={roundingId} className="mb-1 block text-sm font-semibold">
                {t.rounding}
              </label>
              <select
                id={roundingId}
                className={select}
                value={form.rounding}
                onChange={(event) =>
                  set({ rounding: event.target.value === "halfEven" ? "halfEven" : "halfUp" })
                }
              >
                {(["halfUp", "halfEven"] as const).map((rounding) => (
                  <option key={rounding} value={rounding}>
                    {t.roundings[rounding]}
                  </option>
                ))}
              </select>
            </div>
          </TabPanel>
          <p className="mt-5 text-sm text-mute">{t.privacy}</p>
        </Tabs>
        <section
          aria-labelledby="result"
          data-result={mode}
          className="min-w-0 self-start rounded-lg border border-line bg-card p-4 md:p-6"
        >
          <h2 id="result" className="mb-3 text-xl font-bold">
            {t.result}
          </h2>
          {result() ?? (
            <p data-invalid-input className="text-mute">
              {t.fix}
            </p>
          )}
        </section>
      </div>
    </section>
  )
}
