import { useState } from "react"
import { Link } from "react-aria-components"
import { AdSlot } from "./AdSlot.tsx"
import { Calculator, CurrencySelect, NumberInput } from "./Calculator.tsx"
import { COPY, LANGS, type Copy, type Lang } from "./copy.ts"
import { Footer, GithubIcon } from "./Footer.tsx"
import { addAmounts, formatAmount, parseAmount, type Currency } from "./money.ts"
import { BASE, pagePath, REPOSITORY } from "./seo.ts"

function CurrencyCheck({ t }: { t: Copy }) {
  const [entries, setEntries] = useState<{ amount: string; currency: Currency }[]>([
    { amount: "100", currency: "USD" },
    { amount: "100", currency: "JPY" },
  ])
  const parsed = entries.map(({ amount, currency }) => parseAmount(amount, currency))
  const values = parsed.flatMap((item, i): [Currency, bigint][] => {
    const currency = entries[i]?.currency
    return "value" in item && currency !== undefined ? [[currency, item.value]] : []
  })
  const [a, b] = values
  const sum = a && b ? addAmounts(a, b) : undefined
  return (
    <div className="mt-4 rounded-lg border border-line bg-card p-4 md:p-6">
      <div className="grid gap-6 md:grid-cols-2">
        {entries.map((entry, i) => {
          const label = i === 0 ? t.first : t.second
          const item = parsed[i]
          const set = (patch: Partial<typeof entry>) =>
            setEntries(entries.map((old, j) => (j === i ? { ...old, ...patch } : old)))
          return (
            <fieldset key={label} className="grid grid-cols-[3fr_2fr] gap-3">
              <legend className="mb-2 font-semibold">{label}</legend>
              <NumberInput
                name={`add-${i}`}
                label={t.amount}
                value={entry.amount}
                onChange={(amount) => set({ amount })}
                error={item && "error" in item ? t.errors[item.error] : undefined}
              />
              <CurrencySelect
                t={t}
                label={t.currency}
                value={entry.currency}
                onChange={(currency) => set({ currency })}
              />
            </fieldset>
          )
        })}
      </div>
      <p
        role="status"
        data-sum={sum === undefined ? "invalid" : sum === null ? "null" : sum.amount.toString()}
        className={`mt-5 rounded-md px-4 py-3 font-semibold ${sum ? "bg-good-bg text-good" : "bg-bad-bg text-bad"}`}
      >
        {sum === undefined
          ? t.fix
          : sum === null
            ? t.mismatch
            : t.sum(formatAmount(sum.amount, sum.currency))}
      </p>
    </div>
  )
}

export function App({ lang }: { lang: Lang }) {
  const t = COPY[lang]
  return (
    <>
      <header className="border-b border-line bg-card">
        <div className="mx-auto flex h-14 max-w-6xl items-center gap-2 px-4 md:gap-3 md:px-8">
          <Link
            href={pagePath(lang)}
            className="flex items-center gap-2 text-sm font-semibold whitespace-nowrap md:text-base"
          >
            <img src={`${BASE}favicon.svg`} alt="" width={28} height={28} />
            Money Split
          </Link>
          <Link
            href={t.footer.portfolioHref}
            className="hidden text-sm text-mute hover:text-ink hover:underline md:inline"
          >
            by conao3
          </Link>
          <nav aria-label={t.langNav} className="ml-auto flex text-sm">
            {LANGS.map((other) => (
              <a
                key={other}
                href={pagePath(other)}
                hrefLang={other}
                lang={other}
                aria-current={other === lang ? "page" : undefined}
                className="rounded-md px-1.5 py-1.5 whitespace-nowrap text-mute hover:text-ink aria-[current=page]:bg-sunken aria-[current=page]:font-semibold aria-[current=page]:text-ink md:px-2.5"
              >
                {{ en: "English", ja: "日本語" }[other]}
              </a>
            ))}
          </nav>
          <Link
            href={REPOSITORY}
            aria-label={t.source}
            className="hidden p-1.5 hover:text-accent md:block"
          >
            <GithubIcon size={20} />
          </Link>
        </div>
      </header>
      <main className="mx-auto max-w-6xl px-4 md:px-8">
        <div className="max-w-3xl pt-8 pb-6">
          <h1 className="text-3xl leading-tight font-bold tracking-tight text-balance md:text-4xl">
            {t.heading}
          </h1>
          <p className="mt-3 text-lg text-mute">{t.lead}</p>
        </div>
        <Calculator t={t} />
        <section className="mt-14">
          <h2 className="text-2xl font-bold">{t.howHeading}</h2>
          <div className="mt-4 grid gap-x-10 gap-y-6 md:grid-cols-2">
            {t.how.map(({ heading, text }) => (
              <div key={heading}>
                <h3 className="text-lg font-semibold">{heading}</h3>
                <p className="mt-1">{text}</p>
              </div>
            ))}
          </div>
        </section>
        <section className="mt-14">
          <h2 className="text-2xl font-bold">{t.compareHeading}</h2>
          <p className="mt-2 max-w-3xl">{t.compareLead}</p>
          <div data-scroll-x className="mt-4 overflow-x-auto rounded-lg border border-line bg-card">
            <table className="w-full min-w-[40rem] text-left text-[0.9375rem]">
              <thead className="border-b border-line text-sm text-mute">
                <tr>
                  {Object.values(t.compareColumns).map((column) => (
                    <th key={column} className="px-4 py-2.5 font-semibold">
                      {column}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {t.compareRows.map((row) => (
                  <tr key={row.input} className="border-b border-line tabular-nums last:border-0">
                    <th className="px-4 py-2 font-normal">{row.input}</th>
                    <td className="px-4 py-2 text-mute">{row.exact}</td>
                    <td className="px-4 py-2">{row.shortcut}</td>
                    <td className="px-4 py-2 font-semibold">{row.here}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="mt-4 max-w-3xl">{t.compareNote}</p>
        </section>
        <section className="mt-14">
          <h2 className="text-2xl font-bold">{t.safetyHeading}</h2>
          <p className="mt-2 max-w-3xl">{t.safetyLead}</p>
          <CurrencyCheck t={t} />
        </section>
        <section className="mt-14 max-w-3xl">
          <h2 className="text-2xl font-bold">{t.limitsHeading}</h2>
          <ul className="mt-2 list-disc space-y-2 pl-5">
            {t.limits.map((limit) => (
              <li key={limit}>{limit}</li>
            ))}
          </ul>
        </section>
        <AdSlot label={t.adLabel} />
      </main>
      <Footer t={t} />
    </>
  )
}
