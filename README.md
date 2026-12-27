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
  <a href="#key-capabilities">Capabilities</a> |
  <a href="#verification">Verification</a> |
  <a href="#documentation">Docs</a> |
  <a href="#development">Development</a>
</p>

# leancent

Splitting `$100.00` three ways with rounded decimals pays `$33.33 × 3 = $99.99`, losing `$0.01`. Prorating `$100.00` over `17/31` days by rounding a daily rate first yields `$3.23 × 17 = $54.91` instead of `$54.84`, and untagged numbers let `USD` cents and `JPY` yen add together silently. `leancent` represents money as arbitrary-precision signed minor-unit integers indexed by currency in Lean 4 (`v4.35.0`, zero external Lake dependencies) and compiles `Leancent.Bindings` via [leanfran](https://github.com/conao3/lean-leanfran) to TypeScript, Python, Rust, and Go.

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

## Key capabilities

- **Currency-indexed minor units**: Adding `USD` and `JPY` fails at compile time in Lean; exact arbitrary-precision integers eliminate floating-point drift.
- **Proven splits, allocations & rounding**: `split`, cumulative `allocate`, Hamilton `allocateLargest`, `mulDiv`, `percent`, and `divRound` (`halfUp` / `halfEven`, symmetric around zero) guarantee conservation of total minor units.
- **Double-entry `Ledger` & CLI**: `Transaction.check?` enforces zero-sum postings with `Ledger.net_zero` / `Ledger.net_post` conservation proofs; `lake exe leancent` exposes `split`, `allocate`, and `ledger`.

## Verification

Universal Lean 4 theorems prove total conservation, split fairness (`≤ 1` minor unit), quota bounds (`|p * W - m * w| < W`), rounding error bounds, sign symmetry, and `Leancent.Bindings` delegation. Host runtimes (TS, Python, Rust, Go) are cross-checked by 81 shared parity cases, 1,300 seeded random differential tests, 4,096-item stack-safety tests, and 5 fresh downstream consumer builds. See [AGENTS.md](AGENTS.md) for the complete theorem and `leanassay` audit inventory.

## Documentation

- [Usage, allocation, ledger & rounding reference](docs/usage.md): Full Lean API examples, `allocateLargest`, `Ledger`, CLI usage, and rounding tables.

## Development

```sh
nix develop -c make check                        # format, metadata, lake build --wfail, leankeel, lake test, parity
nix develop -c make audit                        # leanassay mutation audit
nix develop .#bindings -c make test-bindings     # TS typecheck + 4-language parity & examples
nix develop .#bindings -c make test-consumers    # 5 fresh downstream consumers + Quick start snippets
```

## License

[Apache-2.0](LICENSE)
