import type { Currency, InputError, Rounding } from "./money.ts"

export const LANGS = ["en", "ja"] as const
export type Lang = (typeof LANGS)[number]
export const MODES = ["even", "weight", "days"] as const
export type Mode = (typeof MODES)[number]

export type Preset = { label: string; currency: Currency; amount: string } & (
  | { mode: "even"; people: string }
  | { mode: "weight"; weights: string[]; names?: string[] }
  | { mode: "days"; days: string; period: string }
)

const en = {
  title: "Money Allocation Calculator: Split to the Penny | leancent",
  description:
    "Split an amount evenly, by weight, or by days. The shares always add up to the total, and you can see who gets the extra penny. Free, runs in your browser.",
  heading: "Money Allocation Calculator",
  lead: "Split an amount evenly, by weight, or by days. The shares always add up to the total, down to the last cent.",
  langNav: "Language",
  source: "Source code on GitHub",
  tool: "Calculator",
  modes: {
    even: "Split evenly",
    weight: "Split by weight",
    days: "Prorate by days",
  } satisfies Record<Mode, string>,
  modeLabel: "How to split",
  presetLabel: "Examples",
  presets: [
    { label: "$100 for 3 people", currency: "USD", amount: "100.00", mode: "even", people: "3" },
    {
      label: "Rent by room size",
      currency: "USD",
      amount: "2400.00",
      mode: "weight",
      weights: ["14.5", "11", "9.5"],
      names: ["Large room", "Medium room", "Small room"],
    },
    {
      label: "2¢ by 2, 1, 1",
      currency: "USD",
      amount: "0.02",
      mode: "weight",
      weights: ["2", "1", "1"],
    },
    {
      label: "$10 refund for 3 people",
      currency: "USD",
      amount: "-10.00",
      mode: "even",
      people: "3",
    },
    {
      label: "17 of 31 days",
      currency: "USD",
      amount: "100.00",
      mode: "days",
      days: "17",
      period: "31",
    },
  ] satisfies Preset[] as Preset[],
  currency: "Currency",
  currencies: { USD: "USD ($)", JPY: "JPY (¥)" } satisfies Record<Currency, string>,
  amount: "Amount",
  people: "Number of people",
  person: (n: number) => `Share ${n}`,
  name: "Name",
  weight: "Weight",
  weightHint: "Use any numbers: percentages, room sizes, hours, or invested amounts.",
  add: "Add a share",
  remove: (name: string) => `Remove ${name}`,
  days: "Days used",
  period: "Days in the period",
  rounding: "Rounding",
  roundings: {
    halfUp: "Half up (away from zero)",
    halfEven: "Half even (bankers' rounding)",
  } satisfies Record<Rounding, string>,
  errors: {
    empty: "Enter a number.",
    format: "Enter a plain number, such as 1234.50.",
    decimals: "This amount has more decimal places than the currency.",
    size: "Use up to 30 digits.",
    range: "This number is out of range.",
    zero: "At least one weight must be greater than 0.",
    currency: "The symbol in the amount does not match the selected currency.",
  } satisfies Record<InputError, string>,
  peopleRange: (max: number) => `Enter a whole number from 1 to ${max}.`,
  daysRange: (max: number) => `Enter whole days, up to ${max}. The period must be at least 1 day.`,
  result: "Result",
  fix: "Correct the fields above to see the result.",
  columns: {
    share: "Share",
    amount: "Amount",
    exact: "Before rounding",
    alone: "Rounded on its own",
  },
  extraNote: (unit: string) => `Marked shares include one leftover ${unit}.`,
  units: { USD: "cent", JPY: "yen" } satisfies Record<Currency, string>,
  total: "Total",
  exactTotal: (total: string) => `The shares add up to ${total}.`,
  aloneSame: "Rounding each share on its own gives the same total here.",
  aloneOff: (total: string, difference: string) =>
    `Rounding each share on its own would give ${total}, which is off by ${difference}.`,
  copy: "Copy as a table",
  copied: "Copied",
  copyFailed: "Could not copy",
  used: (days: string, period: string) => `For ${days} of ${period} days`,
  rest: "Rest of the period",
  rateFirst: (rate: string, days: string, total: string) =>
    `Rounding the daily rate to ${rate} first and multiplying by ${days} would give ${total}.`,
  rateOff: (difference: string) => `That is off by ${difference}.`,
  rateSame: "That is the same amount here.",
  code: "The same calculation in TypeScript",
  privacy: "The calculation runs in your browser. Your amounts are not uploaded.",
  howHeading: "How the leftover pennies are assigned",
  how: [
    {
      heading: "Even split",
      text: "Everyone gets the amount divided by the number of people, rounded down. The cents that are left go to the first shares, one each. $100.00 for three people becomes $33.34, $33.33 and $33.33.",
    },
    {
      heading: "Weighted split",
      text: "The calculator adds up the exact shares in order and rounds each running total up to a whole cent. A share is the difference between one running total and the next. Every share stays less than one cent away from its exact value, and a weight of 0 gets nothing.",
    },
    {
      heading: "Proration",
      text: "The amount is multiplied by the days used, divided by the days in the period, and rounded once at the end. Rounding a daily rate first adds a small error for every day.",
    },
    {
      heading: "Refunds",
      text: "A negative amount is split exactly like the positive one, with the sign changed, so each line of a refund cancels the matching line of the charge.",
    },
  ],
  compareHeading: "Why the usual shortcut goes wrong",
  compareLead:
    "For a weighted split, a common method rounds every share down and hands the leftover cents to the first shares. The total is right, but a single share can be a full cent off.",
  compareColumns: {
    input: "Split",
    exact: "Exact shares",
    shortcut: "Shortcut",
    here: "This calculator",
  },
  compareRows: [
    { input: "2¢ by 2, 1, 1", exact: "1, 0.5, 0.5", shortcut: "2, 0, 0", here: "1, 1, 0" },
    { input: "5¢ by 0, 1, 1", exact: "0, 2.5, 2.5", shortcut: "1, 2, 2", here: "0, 3, 2" },
  ],
  compareNote:
    "In the first row, the shortcut gives everything to the share that should get half. In the second, a share with weight 0 gets a cent. The result also depends on the order of the weights: the same weights in another order can move a leftover cent to a different share.",
  safetyHeading: "Amounts in different currencies are not added",
  safetyLead:
    "A plain number does not know its currency, so $100 plus ¥100 can become 200 without an error. leancent keeps the currency with the amount and returns null instead of a wrong sum.",
  first: "First amount",
  second: "Second amount",
  sum: (total: string) => `Sum: ${total}`,
  mismatch: "No sum (null): the currencies are different.",
  limitsHeading: "What to know before you use the result",
  limits: [
    "US dollars and Japanese yen are supported, with no exchange rates. For another currency with two decimal places, the dollar setting gives the same split.",
    "If a law or a contract sets the rounding rule, as for some taxes and payrolls, follow that rule.",
    "The allocation rules are written in Lean 4, with proofs that the shares add up to the total and stay within one cent of the exact share. This page runs the TypeScript generated from them. Reading the input and displaying the result are outside the proofs.",
  ],
  footer: {
    bio: "Software engineer building backend services, web apps, and open-source tools.",
    nav: "Author links",
    blog: "Blog (Conao3 Notes)",
    portfolio: "Portfolio",
    portfolioHref: "https://s.conao3.com/en/portfolio/",
    tools: "Public tools",
    contributions: "OSS contributions",
    contributionsHref: "https://s.conao3.com/en/contributions/",
    article: "Fixing Money Allocation & Rounding in Lean 4 with leancent",
    articleHref: "https://s.conao3.com/blog/2026/69019d",
    articleSummary:
      "How five money libraries split the same amounts, and how one set of rules runs in four languages.",
    other: "日本語の解説記事",
    otherHref: "https://s.conao3.com/blog/2026/78d188",
    otherLang: "ja" as Lang,
    package: "leancent on npm",
  },
}

export type Copy = typeof en

const ja: Copy = {
  title: "金額の按分計算シミュレータ: 端数まで合う割り勘と日割り | leancent",
  description:
    "金額を人数、比率、日数で按分し、端数を 1 円単位で割り振ります。内訳の合計は必ず元の金額と一致し、どこに端数が付いたかを表で確認できます。登録は不要で、計算はブラウザ内で行います。",
  heading: "金額の按分計算シミュレータ",
  lead: "金額を人数、比率、日数で按分します。端数を割り振ったあとの合計は、必ず元の金額と一致します。",
  langNav: "言語",
  source: "GitHub のソースコード",
  tool: "按分計算",
  modes: { even: "人数で割り勘", weight: "比率で按分", days: "日割り" },
  modeLabel: "分け方",
  presetLabel: "例",
  presets: [
    { label: "1 万円を 3 人で割り勘", currency: "JPY", amount: "10000", mode: "even", people: "3" },
    {
      label: "家賃を部屋の広さで按分",
      currency: "JPY",
      amount: "145000",
      mode: "weight",
      weights: ["8", "6", "4.5"],
      names: ["8 畳", "6 畳", "4.5 畳"],
    },
    {
      label: "経費を 5:3:2 で按分",
      currency: "JPY",
      amount: "33333",
      mode: "weight",
      weights: ["5", "3", "2"],
      names: ["営業部", "開発部", "総務部"],
    },
    {
      label: "1,000 円の返金を 3 人に按分",
      currency: "JPY",
      amount: "-1000",
      mode: "even",
      people: "3",
    },
    {
      label: "月額を 31 日中 17 日で日割り",
      currency: "JPY",
      amount: "9800",
      mode: "days",
      days: "17",
      period: "31",
    },
  ],
  currency: "通貨",
  currencies: { USD: "米ドル ($)", JPY: "日本円 (¥)" },
  amount: "金額",
  people: "人数",
  person: (n) => `${n} 人目`,
  name: "名前",
  weight: "比率",
  weightHint: "割合、面積、時間、出資額など、どの数値でも入力できます。",
  add: "行を追加",
  remove: (name) => `${name}を削除`,
  days: "利用日数",
  period: "期間の日数",
  rounding: "端数処理",
  roundings: { halfUp: "四捨五入", halfEven: "偶数への丸め (銀行丸め)" },
  errors: {
    empty: "数値を入力してください。",
    format: "1234 のような数値を入力してください。",
    decimals: "この通貨で使える小数点以下の桁数を超えています。",
    size: "30 桁以内で入力してください。",
    range: "入力できる範囲を超えています。",
    zero: "1 つ以上の比率を 0 より大きくしてください。",
    currency: "金額に付いた通貨記号が、選択した通貨と違います。",
  },
  peopleRange: (max) => `1 から ${max} までの整数を入力してください。`,
  daysRange: (max) => `日数は ${max} 以下の整数で入力してください。期間は 1 日以上にしてください。`,
  result: "計算結果",
  fix: "上の入力内容を修正すると、結果が表示されます。",
  columns: { share: "内訳", amount: "金額", exact: "端数処理前", alone: "個別に四捨五入" },
  extraNote: (unit) => `印の付いた行には、余った端数の 1 ${unit}が含まれます。`,
  units: { USD: "セント", JPY: "円" },
  total: "合計",
  exactTotal: (total) => `内訳の合計は ${total} で、元の金額と一致します。`,
  aloneSame: "この金額では、1 行ずつ四捨五入しても合計が一致します。",
  aloneOff: (total, difference) =>
    `1 行ずつ四捨五入すると合計が ${total} になり、${difference} ずれます。`,
  copy: "表をコピー",
  copied: "コピーしました",
  copyFailed: "コピーできませんでした",
  used: (days, period) => `${period} 日中 ${days} 日分`,
  rest: "残りの日数分",
  rateFirst: (rate, days, total) =>
    `日額を先に ${rate} に丸めてから ${days} 日分を計算すると ${total} になります。`,
  rateOff: (difference) => `差額は ${difference} です。`,
  rateSame: "この金額では差は出ません。",
  code: "同じ計算を TypeScript で書く場合",
  privacy: "計算はブラウザ内で行います。入力した金額は送信されません。",
  howHeading: "端数の割り振り方",
  how: [
    {
      heading: "人数で割り勘",
      text: "金額を人数で割って切り捨て、余った端数を先頭から 1 円ずつ割り振ります。10,000 円を 3 人で割ると、3,334 円、3,333 円、3,333 円になります。",
    },
    {
      heading: "比率で按分",
      text: "端数処理前の金額を上から順に足し、その累計を 1 円単位に切り上げます。隣り合う累計の差が各行の金額です。どの行も端数処理前の金額との差は 1 円未満で、比率 0 の行は 0 円になります。",
    },
    {
      heading: "日割り",
      text: "金額に利用日数を掛けてから期間の日数で割り、最後に 1 回だけ丸めます。日額を先に丸めると、日数分の誤差が積み重なります。",
    },
    {
      heading: "返金",
      text: "マイナスの金額は、プラスの金額と同じ分け方で符号だけを変えます。請求と返金の内訳は、行ごとに打ち消し合います。",
    },
  ],
  compareHeading: "切り捨てて先頭に足す方法で起きるずれ",
  compareLead:
    "比率での按分には、各行を切り捨て、余りを先頭から 1 円ずつ足す方法がよく使われます。合計は合いますが、1 行の金額が 1 円ずれることがあります。",
  compareColumns: {
    input: "按分",
    exact: "端数処理前",
    shortcut: "切り捨てて先頭に加算",
    here: "このページの計算",
  },
  compareRows: [
    { input: "2 円を 2:1:1", exact: "1、0.5、0.5", shortcut: "2、0、0", here: "1、1、0" },
    { input: "5 円を 0:1:1", exact: "0、2.5、2.5", shortcut: "1、2、2", here: "0、3、2" },
  ],
  compareNote:
    "1 つ目の例では、半額を受け取るはずの行に全額が付きます。2 つ目の例では、比率 0 の行に 1 円が付きます。比率で按分した結果は並び順によっても変わります。同じ比率でも順番を入れ替えると、端数の付く行が変わることがあります。",
  safetyHeading: "通貨の違う金額は合計しません",
  safetyLead:
    "数値だけで計算すると、100 ドルと 100 円を足した 200 がエラーなしで返ります。leancent は金額と通貨を組で扱い、通貨が違う場合は合計の代わりに null を返します。",
  first: "1 つ目の金額",
  second: "2 つ目の金額",
  sum: (total) => `合計: ${total}`,
  mismatch: "合計なし (null): 通貨が違います。",
  limitsHeading: "利用前の確認事項",
  limits: [
    "対応する通貨は日本円と米ドルで、為替換算はしません。",
    "税金、社会保険料、給与など、法令や契約で端数処理の方法が決まっている場合は、その方法に従ってください。",
    "按分の規則は Lean 4 で書いており、合計が元の金額と一致することと、各行の差が 1 円未満に収まることを証明しています。このページは、そこから生成した TypeScript を実行しています。入力の読み取りと結果の表示は証明の対象外です。",
  ],
  footer: {
    bio: "バックエンドと Web 開発を中心に、OSS や開発ツールを制作しています。",
    nav: "作者の活動リンク",
    blog: "ブログ (Conao3 Notes)",
    portfolio: "ポートフォリオ",
    portfolioHref: "https://s.conao3.com/ja/portfolio/",
    tools: "公開ツール一覧",
    contributions: "OSS 貢献",
    contributionsHref: "https://s.conao3.com/ja/contributions/",
    article: "金額按分の端数破綻と言語間の1セントずれをLean 4で解決するleancentを作った",
    articleHref: "https://s.conao3.com/blog/2026/78d188",
    articleSummary:
      "5 つの金額計算ライブラリの按分結果と、4 言語で同じ規則を使う方法を解説しています。",
    other: "Article in English",
    otherHref: "https://s.conao3.com/blog/2026/69019d",
    otherLang: "en",
    package: "npm の leancent",
  },
}

export const COPY: Record<Lang, Copy> = { en, ja }
