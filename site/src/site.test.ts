import { readdirSync, readFileSync } from "node:fs"
import { join } from "node:path"
import { describe, expect, it } from "vite-plus/test"
import { COPY, LANGS } from "./copy.ts"
import {
  addAmounts,
  formatAmount,
  formatExact,
  parseAmount,
  parseCount,
  parseWeights,
  prorate,
  splitByWeight,
  splitEvenly,
} from "./money.ts"
import { renderFiles } from "./prerender.tsx"
import {
  ADSENSE_CLIENT,
  ADSENSE_SLOT,
  BASE,
  ORIGIN,
  pageFile,
  pagePath,
  pageUrl,
  parseLang,
} from "./seo.ts"

const root = join(import.meta.dirname, "..")
const read = (path: string) => readFileSync(join(root, path), "utf8")
const files = new Map(renderFiles(read("index.html")).map(({ file, text }) => [file, text]))
const page = (lang: (typeof LANGS)[number]) => files.get(pageFile(lang)) ?? ""
const all = (text: string, pattern: RegExp) => [...text.matchAll(pattern)].map((match) => match[1])
const amounts = ({ shares }: ReturnType<typeof splitEvenly>) => shares.map((share) => share.amount)

const list = (text: string) => text.split(/[,、]\s*/).map(BigInt)
const version = (path: string): string => JSON.parse(read(path)).dependencies.leanfran

describe("input", () => {
  it("reads amounts without floating-point rounding", () => {
    expect(parseAmount("$1,234.5", "USD")).toEqual({ value: 123450n })
    expect(parseAmount("0.29", "USD")).toEqual({ value: 29n })
    expect(parseAmount("90071992547409931.01", "USD")).toEqual({ value: 9007199254740993101n })
    expect(parseAmount("-.5", "USD")).toEqual({ value: -50n })
    expect(parseAmount("１２，３４５円", "JPY")).toEqual({ value: 12345n })
    expect(parseAmount("100.00", "JPY")).toEqual({ value: 100n })
  })

  it("rejects what it cannot read", () => {
    expect(parseAmount("", "USD")).toEqual({ error: "empty" })
    expect(parseAmount("1.005", "USD")).toEqual({ error: "decimals" })
    expect(parseAmount("0.5", "JPY")).toEqual({ error: "decimals" })
    for (const text of ["abc", "1e5", ".", "-", "1.2.3", "NaN"])
      expect(parseAmount(text, "USD"), text).toEqual({ error: "format" })
    expect(parseAmount("9".repeat(31), "JPY")).toEqual({ error: "size" })
    expect(parseCount("0", 50)).toEqual({ error: "range" })
    expect(parseCount("2.5", 50)).toEqual({ error: "format" })
    expect(parseCount("51", 50)).toEqual({ error: "range" })
  })

  it("rejects commas that do not group thousands", () => {
    expect(parseAmount("-1,234,567.89", "USD")).toEqual({ value: -123456789n })
    for (const text of ["1,5", "12,34", "1234,567", ",100", "100,", "1,234,56", "1.234,567", ","])
      expect(parseAmount(text, "USD"), text).toEqual({ error: "format" })
    expect(parseCount("1,2", 50)).toEqual({ error: "format" })
    expect(parseWeights(["33,3", "1,000"]).errors).toEqual(["format", null])
  })

  it("rejects the symbol of the other currency", () => {
    for (const text of ["¥100", "￥100", "100円"]) {
      expect(parseAmount(text, "USD"), text).toEqual({ error: "currency" })
      expect(parseAmount(text, "JPY"), text).toEqual({ value: 100n })
    }
    expect(parseAmount("$100", "JPY")).toEqual({ error: "currency" })
    expect(parseAmount("$100", "USD")).toEqual({ value: 10000n })
    expect(parseWeights(["$500", "¥500"]).weights).toEqual([500n, 500n])
  })

  it("scales decimal weights to whole numbers", () => {
    expect(parseWeights(["33.3", "66.70", "0"]).weights).toEqual([3330n, 6670n, 0n])
    expect(parseWeights(["1", "-1"]).errors).toEqual([null, "range"])
    expect(parseWeights(["0", "0"])).toEqual({ weights: null, errors: ["zero", "zero"] })
  })
})

describe("allocation", () => {
  it("matches the results in the articles", () => {
    expect(amounts(splitEvenly("USD", 10000n, 3n))).toEqual([3334n, 3333n, 3333n])
    expect(amounts(splitEvenly("USD", 2n, 4n))).toEqual([1n, 1n, 0n, 0n])
    expect(amounts(splitByWeight("USD", 2n, [1n, 1n, 1n, 1n]))).toEqual([1n, 0n, 1n, 0n])
    expect(amounts(splitByWeight("USD", -10n, [1n, 1n, 1n]))).toEqual([-4n, -3n, -3n])
    expect(prorate("USD", 10000n, 17n, 31n, "halfEven")).toEqual({
      used: 5484n,
      rest: 4516n,
      rate: 323n,
      rateFirst: 5491n,
    })
  })

  it("matches the comparison tables", () => {
    for (const lang of LANGS)
      for (const { input, here, shortcut } of COPY[lang].compareRows) {
        const [amount = 0, ...weights] = (input.match(/\d+/g) ?? []).map(Number)
        expect(amounts(splitByWeight("USD", BigInt(amount), weights.map(BigInt)))).toEqual(
          list(here),
        )
        const total = weights.reduce((a, b) => a + b, 0)
        const floors = weights.map((weight) => Math.floor((amount * weight) / total))
        const left = amount - floors.reduce((a, b) => a + b, 0)
        expect(floors.map((n, i) => BigInt(n + (i < left ? 1 : 0)))).toEqual(list(shortcut))
      }
  })

  it("keeps the total and stays within one unit of every exact share", () => {
    for (const amount of [0n, 1n, -1n, 99_999n, -12_345n, 10n ** 25n + 7n])
      for (const weights of [[1n], [1n, 1n, 1n], [145n, 110n, 95n], [0n, 7n, 0n, 3n], [1n, 999n]]) {
        const { shares, total } = splitByWeight("JPY", amount, weights)
        expect(total).toBe(amount)
        for (const { amount: share, exact } of shares) {
          const gap = share * exact[1] - exact[0]
          expect(gap < exact[1] && -gap < exact[1]).toBe(true)
        }
      }
  })

  it("does not add different currencies", () => {
    expect(addAmounts(["USD", 10000n], ["JPY", 100n])).toBeNull()
    expect(addAmounts(["USD", 10000n], ["USD", 250n])?.amount).toBe(10250n)
  })
})

describe("display", () => {
  it("formats amounts", () => {
    expect(formatAmount(-123456789n, "USD")).toBe("-$1,234,567.89")
    expect(formatAmount(5n, "USD")).toBe("$0.05")
    expect(formatAmount(1000n, "JPY")).toBe("¥1,000")
    expect(formatExact([10000n, 3n], "USD")).toBe("$33.33333…")
    expect(formatExact([1n, 2n], "USD")).toBe("$0.005")
    expect(formatExact([-1n, 3n], "JPY")).toBe("-¥0.333…")
    expect(formatExact([10000n, 4n], "JPY")).toBe("¥2,500")
  })
})

it("uses the leanfran runtime that the bindings were generated for", () => {
  expect(version("package.json")).toBe(version("../bindings/typescript/package.json"))
})

describe("routes", () => {
  it("maps paths to languages", () => {
    expect(LANGS.map(pagePath)).toEqual([BASE, `${BASE}ja/`])
    expect(parseLang(`${BASE}ja`)).toBe("ja")
    expect(parseLang(`${BASE}ja/`)).toBe("ja")
    expect(parseLang(BASE)).toBe("en")
    expect(parseLang(`${BASE}japan/`)).toBe("en")
  })

  it("has a distinct title and description per language", () => {
    for (const lang of LANGS) expect(COPY[lang].description.length).toBeLessThanOrEqual(160)
    for (const key of ["title", "description", "heading"] as const) {
      expect(new Set(LANGS.map((lang) => COPY[lang][key])).size).toBe(LANGS.length)
    }
  })
})

describe.each(LANGS)("%s page", (lang) => {
  const html = page(lang)
  const head = html.slice(0, html.indexOf("</head>"))

  it("has one of each search tag", () => {
    expect(html).toContain(`<html lang="${lang}">`)
    expect(all(head, /<title>([^<]+)</g)).toEqual([COPY[lang].title])
    expect(all(head, /<meta name="description" content="([^"]+)"/g)).toEqual([
      COPY[lang].description,
    ])
    expect(all(head, /<link rel="canonical" href="([^"]+)"/g)).toEqual([pageUrl(lang)])
    expect(all(head, /<meta name="author" content="([^"]+)"/g)).toEqual(["conao3"])
    expect(all(head, /<meta property="og:image" content="([^"]+)"/g)).toEqual([
      `${ORIGIN}${BASE}og/${lang}.png`,
    ])
    expect(head).toContain('name="twitter:card" content="summary_large_image"')
    const properties = all(head, /<meta property="([^"]+)"/g)
    expect(new Set(properties).size).toBe(properties.length)
  })

  it("links every language and the default", () => {
    const links = all(head, /hreflang="([^"]+" href="[^"]+)"/g)
    expect(links).toEqual([
      `en" href="${pageUrl("en")}`,
      `ja" href="${pageUrl("ja")}`,
      `x-default" href="${pageUrl("en")}`,
    ])
  })

  it("has parseable structured data", () => {
    const [json] = all(head, /<script type="application\/ld\+json">(.*?)<\/script>/g)
    const data: { "@graph": { "@type": string }[] } = JSON.parse(json ?? "")
    expect(data["@graph"].map((node) => node["@type"])).toEqual([
      "WebPage",
      "WebApplication",
      "BreadcrumbList",
      "Person",
    ])
  })

  it("contains the text and the first result without JavaScript", () => {
    expect(all(html, /<h1[^>]*>([^<]+)</g)).toEqual([COPY[lang].heading])
    expect(all(html, /data-share="(\d+)"/g)).toEqual(["3334", "3333", "3333"])
    expect(html).toContain(COPY[lang].how[0]?.text)
    expect(html).toContain("https://s.conao3.com/blog/2026/78d188")
    expect(html).toContain("https://s.conao3.com/blog/2026/69019d")
    expect(all(html, /aria-current="page"[^>]*>([^<]+)</g)).toHaveLength(1)
  })

  it("links the Privacy Policy in the page language", () => {
    expect(COPY[lang].footer.privacy).toBe(
      lang === "en" ? "Privacy Policy" : "プライバシーポリシー",
    )
    expect(COPY[lang].footer.privacyHref).toBe(`https://s.conao3.com/${lang}/privacy/`)
    expect(html).toContain(`href="${COPY[lang].footer.privacyHref}"`)
    expect(html).toContain(`>${COPY[lang].footer.privacy}</a>`)
  })

  it("loads AdSense on public pages and labels the ad slot", () => {
    expect(ADSENSE_CLIENT).toBe("ca-pub-6967466971667895")
    expect(ADSENSE_SLOT).toBe("7842747138")
    expect(COPY[lang].adLabel).toBe(lang === "en" ? "Advertisements" : "広告")
    expect(all(head, /<meta name="google-adsense-account" content="([^"]+)"/g)).toEqual([
      ADSENSE_CLIENT,
    ])
    expect(
      all(
        head,
        /<script async src="https:\/\/pagead2\.googlesyndication\.com\/pagead\/js\/adsbygoogle\.js\?client=([^"]+)" crossorigin="anonymous"><\/script>/g,
      ),
    ).toEqual([ADSENSE_CLIENT])
    expect(all(html, /data-ad-client="([^"]+)"/g)).toEqual([ADSENSE_CLIENT])
    expect(all(html, /data-ad-slot="([^"]+)"/g)).toEqual(["7842747138"])
    expect(all(html, /data-ad-format="([^"]+)"/g)).toEqual(["auto"])
    expect(all(html, /data-full-width-responsive="([^"]+)"/g)).toEqual(["true"])
    expect(all(html, /<aside[^>]*aria-label="([^"]+)"/g)).toEqual([COPY[lang].adLabel])
    expect(html).toContain(`>${COPY[lang].adLabel}</p>`)
  })

  it("reserves space for the ad slot", () => {
    expect(html).toContain(
      'class="adsbygoogle block min-h-[250px] overflow-hidden md:min-h-[280px]"',
    )
    expect(html).toContain("min-h-[250px]")
    expect(html).toContain("md:min-h-[280px]")
    expect(html).toContain("overflow-hidden")
  })
})

describe("published text", () => {
  const published = {
    ...Object.fromEntries(files),
    "copy.ts": read("src/copy.ts"),
    "404.html": read("public/404.html"),
    "llms.txt": read("public/llms.txt"),
    _headers: read("public/_headers"),
  }

  it("does not use banned punctuation", () => {
    for (const [name, text] of Object.entries(published)) {
      expect(text.match(/[\u00b7\u30fb\u2014]/g), name).toBeNull()
    }
  })

  it("keeps the 404 page out of search and links back", () => {
    expect(published["404.html"]).toContain('<meta name="robots" content="noindex" />')
    expect(published["404.html"]).toContain(`href="${BASE}"`)
  })

  it("keeps AdSense off the 404 page", () => {
    expect(
      published["404.html"].match(
        /google-adsense-account|adsbygoogle|googlesyndication|ca-pub-/gi,
      ) ?? [],
    ).toEqual([])
  })

  it("scopes every header rule to the base path", () => {
    const rules = published["_headers"].split("\n").filter((line) => /^\S/.test(line))
    expect(rules.length).toBeGreaterThan(0)
    for (const rule of rules) expect(rule.startsWith(BASE), rule).toBe(true)
    expect(published["_headers"]).not.toMatch(/s\.conao3\.com\/(?!tools\/money-split\/)/)
  })

  it("lists every page in the sitemap", () => {
    expect(all(files.get("sitemap.xml") ?? "", /<loc>([^<]+)</g)).toEqual(LANGS.map(pageUrl))
  })

  it("has the image and icon files", () => {
    const names = readdirSync(join(root, "public"), { recursive: true })
    for (const name of [
      "favicon.svg",
      "favicon.ico",
      "apple-touch-icon.png",
      "og/en.png",
      "og/ja.png",
    ]) {
      expect(names).toContain(name)
    }
  })
})
