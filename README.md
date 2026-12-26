<p align="center">
  <img src="docs/assets/banner.png" alt="leancent: Type-safe money arithmetic, rounding, and allocation verified in Lean 4" width="880">
</p>

<p align="center"><strong>Type-safe money arithmetic, rounding, and allocation verified in Lean 4</strong></p>

<p align="center">
  <a href="https://github.com/conao3/lean-leancent/actions/workflows/ci.yml"><img src="https://github.com/conao3/lean-leancent/actions/workflows/ci.yml/badge.svg?branch=master" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/conao3/lean-leancent" alt="License: Apache-2.0"></a>
  <a href="lean-toolchain"><img src="https://img.shields.io/badge/Lean-v4.35.0-blue" alt="Lean v4.35.0"></a>
  <a href="https://github.com/conao3/lean-leancent/stargazers"><img src="https://img.shields.io/github/stars/conao3/lean-leancent?style=flat" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="https://sample.conao3.com/leancent/">Live demo</a> |
  <a href="#quick-start">Quick start</a> |
  <a href="#usage">Usage</a> |
  <a href="#rounding">Rounding</a> |
  <a href="#verification">Verification</a> |
  <a href="#development">Development</a> |
  <a href="#license">License</a>
</p>

# leancent

Splitting `$100.00` three ways with rounded decimals pays `$33.33 × 3 = $99.99`, losing `$0.01`. Prorating `$100.00` over `17/31` days by rounding a daily rate first yields `$3.23 × 17 = $54.91` instead of `$54.84`, and untagged numbers let `USD` cents and `JPY` yen add together silently.

Run a proven three-way split in one command (or try the [live demo](https://sample.conao3.com/leancent/)):

```sh
uv run --with leancent python -c 'import leancent as lc; print([lc.format_money(p) for p in lc.split(lc.usd(10000), 3)])'
```

```text
Before (float / intermediate rounding):
  [round(100.00 / 3, 2)] * 3    -> [33.33, 33.33, 33.33]  (sum 99.99, $0.01 lost)
  round(100.00 / 31, 2) * 17    -> 54.91                  ($0.07 daily-rounding drift)

After (leancent minor-unit integers):
  split(usd(10000), 3)                     -> ['USD 33.34', 'USD 33.33', 'USD 33.33']  (sum USD 100.00)
  mulDiv(usd(10000), 17, 31, halfEven)     -> 'USD 54.84'                              (rounded once)
```

`leancent` represents money as arbitrary-precision signed minor-unit integers (`USD` cents, `JPY` yen) indexed by currency in Lean 4 (`v4.35.0`, zero external Lake dependencies) and compiles `Leancent.Bindings` via [leanfran](https://github.com/conao3/lean-leanfran) to TypeScript, Python, Rust, and Go.

## Quick start

For Lean 4, add `leancent` to `lakefile.toml` and run `lake update`:

```toml
[[require]]
name = "leancent"
git = "https://github.com/conao3/lean-leancent"
rev = "v0.2.1"
```

| Language | Install |
| --- | --- |
| TypeScript | `npm install leancent` |
| Python 3.12+ | `uv add leancent` or `pip install leancent` |
| Rust | `cargo add leancent` |
| Go 1.26+ | `go get github.com/conao3/lean-leancent/bindings/go@v0.2.1` |

**Lean 4**

```lean
import Leancent
open Leancent

def main : IO Unit := do
  let parts := (usd 10000).split 3
  let shares := (usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]
  IO.println (parts.map Money.format)   -- [USD 33.34, USD 33.33, USD 33.33]
  IO.println (shares.map Money.format)  -- [USD 0.01, USD 0.00, ..., USD 0.09]
```

**TypeScript**

```ts
import { allocate, format, mkRate, percent, split, usd } from "leancent"

console.log(split(usd(10000n), 3n)!.map(format)) // [ 'USD 33.34', 'USD 33.33', 'USD 33.33' ]
const shares = allocate(usd(10n), [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n])!
console.log(shares.map(format))                  // [ 'USD 0.01', 'USD 0.00', ..., 'USD 0.09' ]
console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfEven"))) // USD 0.16
```

**Python**

```python
import leancent as lc

print([lc.format_money(p) for p in lc.split(lc.usd(10000), 3) or []])
shares = lc.allocate(lc.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]) or []
print([lc.format_money(p) for p in shares])
tax = lc.percent(lc.usd(200), lc.mk_rate(825, 2), lc.RoundingMode.halfEven)
print(lc.format_money(tax))  # USD 0.16
```

**Rust**

```rust
use leancent::{allocate, format, mk_rate, percent, split, usd, Int, Nat, RoundingMode};

fn main() {
    let parts = split(usd(Int::from(10000)), Nat::from(3_u64)).unwrap();
    println!("{:?}", parts.into_iter().map(format).collect::<Vec<_>>());
    let ws: Vec<Nat> = [1_u64, 1, 1, 1, 1, 1, 1, 1, 1, 91].into_iter().map(Nat::from).collect();
    let shares = allocate(usd(Int::from(10)), ws).unwrap();
    println!("{:?}", shares.into_iter().map(format).collect::<Vec<_>>());
    println!("{}", format(percent(usd(Int::from(200)), mk_rate(Nat::from(825_u64), Nat::from(2_u64)), RoundingMode::HalfEven)));
}
```

**Go**

```go
package main

import (
	"fmt"
	"math/big"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

func main() {
	hundred, _ := leancent.Usd(big.NewInt(10000))
	parts, _ := leancent.Split(hundred, big.NewInt(3))
	for _, p := range *parts {
		s, _ := leancent.Format(p)
		fmt.Println(s) // USD 33.34, USD 33.33, USD 33.33
	}
}
```

## Usage

```lean
import Leancent
open Leancent

#eval toString (usd 150 + usd 250)                         -- "USD 4.00"
#eval toString (jpy 500 - jpy 800)                         -- "JPY -300"
-- usd 1 + jpy 1                                           -- compile-time type error

#eval ((usd 10000).split 3).map (fun m => m.amount)                 -- [3334, 3333, 3333]
#eval ((usd (-10000)).split? 3).map (fun xs => xs.map (fun m => m.amount))     -- some [-3334, -3333, -3333]
#eval ((usd 10000).allocate [50, 30, 20]).map (fun m => m.amount)   -- [5000, 3000, 2000]
#eval ((usd 2).allocate [1, 1, 1, 1]).map (fun m => m.amount)       -- [1, 0, 1, 0] (cumulative thresholds)
#eval ((usd 2).split 4).map (fun m => m.amount)                     -- [1, 1, 0, 0] (front-loaded remainder)

#eval ((usd 10000).mulDiv 17 31 .halfEven).amount          -- 5484 ($100 * 17/31 rounded once)
#eval ((usd 10000).percent 8.25 .halfEven).amount          -- 825  (decimal literal without Float)
#eval ((usd 5).divRound 2 .halfUp).amount                  -- 3
#eval ((usd 5).divRound 2 .halfEven).amount                -- 2
```

`split m k h`, `allocate m ws h`, `divRound m d mode h`, and `mulDiv m num den mode h` require a proof `h` that the divisor, denominator, or weight sum is positive. Literal arguments discharge `h` automatically (`(usd 1).split 0` and `(usd 1).allocate []` fail at compile time); runtime inputs can use `split?`, `allocate?`, `div?`, and `mulDiv?`, which return `none` on zero or empty divisors.

Amounts, part counts, and rate exponents have no upper limit. Before passing untrusted input, limit the part count of `split` (the result has that many items) and the exponent of a `Rate` (`percent` computes `10 ^ exponent`).

## Largest remainders and double entry

Use `Money.allocateLargest` for Hamilton allocation. It rounds each proportional
share of the magnitude down, gives one unit to each of the largest remaining
fractions in descending order, and restores the sign. Input order breaks ties.
Zero weights receive zero. The checked form `allocateLargest?` returns `none`
for empty or all-zero weights. Equal weights give the same order as `split`.
The cumulative method `Money.allocate` remains available for prefix rounding.

`Money.total_allocateLargest` proves conservation. `Money.allocateLargest_quota`
proves `|share * sumWeights - amount * weight| < sumWeights` for each recipient.
`Money.split_quota` gives the corresponding strict bound for equal splits.
Matching winning remainders to recipients can take quadratic time, so limit
the number of weights from untrusted inputs.

A `Ledger c` holds transactions of one currency. Each `Posting c` pairs an
account name with a signed change. `Transaction.check?` accepts exactly the
batches whose changes sum to zero, including an empty batch. A transfer
subtracts from the source and adds to the destination. `Ledger.net_zero` and
`Ledger.net_post` prove conservation after combining repeated accounts.

```lean
import Leancent
open Leancent

#eval ((usd 1).allocateLargest [1, 5, 2]).map (fun m => m.amount)  -- [0, 1, 0]
def book := ({} : Ledger .USD).post (.transfer "cash" "rent" (usd 250))
#eval (book.balance "cash").amount                         -- -250
#eval book.net.amount                                      -- 0
```

The CLI accepts USD or JPY and signed integer minor units. Split and allocation
print shares in input order. The ledger command checks a single nonempty batch
of account and amount pairs and prints combined balances in first-seen order.
Invalid input exits with status 1.

```sh
lake exe leancent split USD 2 3                       # 1 1 0
lake exe leancent allocate JPY -1 1 5 2               # 0 -1 0
lake exe leancent ledger USD bank -10 fee 4 fee 6
# bank USD -0.10
# fee USD 0.10
```

## Rounding

Rounding operates on magnitude and reapplies the sign, making every mode symmetric around zero.

| Mode | Non-tie | Tie (exact `.5`) | Examples |
| --- | --- | --- | --- |
| `halfUp` | nearest | away from zero | `5/2 = 3`, `-5/2 = -3` |
| `halfEven` | nearest | to the even neighbor | `5/2 = 2`, `7/2 = 4`, `-5/2 = -2` |

## Verification

- **Lean 4 model**: Universal (`∀`) theorems prove total conservation, part counts, split fairness (`≤ 1` minor unit), proportional quota bounds (`|p * W - m * w| < W`), deterministic prefix sums, half-unit rounding error bounds, tie rules, sign symmetry, and `Leancent.Bindings` delegation for all arbitrary-precision inputs.
- **Trusted boundary & backend tests**: The `leanfran` compiler, host language runtimes, and input decoders sit outside Lean's kernel and are checked against `Leancent.Bindings` by the 81-case shared parity fixture (`bindings/parity-cases.json`), the 1,300-case seeded random differential suite (`DiffMain.lean`), 4,096-item stack-safety tests, and fresh 5-language downstream consumer builds.

See [AGENTS.md](AGENTS.md) for the complete theorem inventory and `leanassay` mutation audit breakdown.

## Development

```sh
nix develop -c make check                        # format, metadata/toolchain, lake build --wfail, leankeel, lake test, Lean parity, script checks
nix develop -c make audit                        # leanassay mutation audit (audit/ package)
nix build                                        # build and run lake test + Lean parity in Nix
nix develop -c make site-check site-browser-test # check and build the calculator page in site/ (needs Chromium)
nix develop .#bindings -c make check-generate    # regenerate and check zero drift in bindings/*/generated
nix develop .#bindings -c make test-bindings     # TS typecheck + 4-language parity & examples
nix develop .#bindings -c make test-diff         # seeded random differential suite across all 4 languages
nix develop .#bindings -c make test-consumers    # build packages and verify 5 fresh downstream consumers (TS skipLibCheck: false) + Quick start snippets
```

GitHub Actions (`.github/workflows/ci.yml`) runs four jobs (`check`, `audit`, `bindings`, and `site`) on `master` pushes and pull requests. Releases are dispatched from `master` with `gh workflow run release.yml --repo conao3/lean-leancent --ref master -f version_bump=patch`, which runs the full test and consumer suite before pushing `v<version>` and `bindings/go/v<version>`.

## License

Apache-2.0. See [LICENSE](LICENSE).
