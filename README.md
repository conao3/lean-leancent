<p align="center">
  <img src="docs/assets/banner.png" alt="leancents: Type-safe money with proven split totals in Lean 4" width="880">
</p>

<p align="center"><strong>Type-safe money with proven split totals in Lean 4</strong></p>

<p align="center">
  <a href="https://github.com/conao3/lean-leancents/actions/workflows/ci.yml"><img src="https://github.com/conao3/lean-leancents/actions/workflows/ci.yml/badge.svg?branch=master" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/conao3/lean-leancents" alt="License: Apache-2.0"></a>
  <a href="lean-toolchain"><img src="https://img.shields.io/badge/Lean-v4.35.0-blue" alt="Lean v4.35.0"></a>
  <a href="https://github.com/conao3/lean-leancents/stargazers"><img src="https://img.shields.io/github/stars/conao3/lean-leancents?style=flat" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> |
  <a href="#usage">Usage</a> |
  <a href="#rounding">Rounding</a> |
  <a href="#splitting">Splitting</a> |
  <a href="#multi-language-bindings-typescript-python-rust-go">Bindings</a> |
  <a href="#development">Development</a> |
  <a href="#license">License</a>
</p>

# leancents

Type-safe money for Lean 4. An amount is a signed integer number of minor
units (cents, yen), and the currency is part of the type, so mixing USD and
JPY is a compile-time error. Splitting is proved to conserve the total.

The name pairs `lean` with `cents`, though each currency uses its own minor unit
(cents for `USD`, yen for `JPY`).

Requires Lean `v4.35.0` (see `lean-toolchain`). No dependencies beyond Lean's
standard library.

## The $100 problem

Split $100 three ways. Each share is $33.333..., and rounding every share to
$33.33 pays out only $99.99: one cent disappears. leancents counts in cents and
hands the remainder out one cent at a time from the first share:

```lean
#eval ((usd 10000).split 3).map (·.amount)   -- [3334, 3333, 3333]
```

The shares always add up to the original amount. This is a theorem
(`Money.total_split`), not a test, so it holds for every amount and every
positive number of shares.

Supported currencies are `USD` (2 decimal places, cents) and `JPY` (0 decimal
places, yen). Amounts are arbitrary-precision signed integers, so values beyond
64-bit integers stay exact.

## Quick start

Packages are currently **local to this repository** (not published to npm,
PyPI, crates.io, or a Go module proxy).

**Prerequisites**: Nix with flakes (`nix develop .#bindings` supplies Lean 4,
`leanfran`, Node.js/npm, TypeScript `tsc`, Python 3.12+/`uv`, Rust/Cargo, Go,
and GCC) plus network access on first run to fetch pinned host dependencies.

**One-command clean-checkout demo** (builds local packages and runs fresh
external consumers for Lean, TypeScript, Python, Rust, and Go):

```sh
git clone https://github.com/conao3/lean-leancents && cd lean-leancents && nix develop .#bindings -c make test-consumers
```

Or use any language individually from a local clone at `/path/to/lean-leancents`
(commands below assume you are inside `nix develop .#bindings` or have the
matching language toolchain installed):

### Lean 4 (Lake path dependency)

In `lakefile.toml` (with `lean-toolchain` matching `leanprover/lean4:v4.35.0`):

```toml
name = "demo"
defaultTargets = ["demo"]

[[require]]
name = "leancents"
path = "/path/to/lean-leancents"

[[lean_exe]]
name = "demo"
root = "Main"
```

In `Main.lean`:

```lean
import LeanCents
open LeanCents

def main : IO Unit := do
  let shares := (usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91] (by decide)
  IO.println (shares.map Money.format)
  -- [USD 0.01, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.09]
```

Run with `lake build --wfail && lake exe demo`.

### TypeScript (local npm tarball; requires Node.js >= 22.6 for native `.ts` execution, tested on Node.js 24, + `tsc`)

```sh
(cd /path/to/lean-leancents/bindings/typescript && npm ci && npm run build && npm pack)
npm init -y && npm pkg set type=module
npm install /path/to/lean-leancents/bindings/typescript/leancents-0.1.0.tgz
```

In `demo.ts` (type-check and run with
`tsc --noEmit --strict --target ES2022 --module NodeNext --moduleResolution NodeNext --skipLibCheck demo.ts && node demo.ts`):

```ts
import { allocate, format, mkRate, percent, usd } from "leancents"

const shares = allocate(usd(10n), [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n])!
console.log(shares.map(format))
// [ 'USD 0.01', 'USD 0.00', ..., 'USD 0.09' ]
console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfEven"))) // USD 0.16
console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfUp")))   // USD 0.17
```

### Python (local wheel; requires Python >= 3.12 + `uv`)

```sh
(cd /path/to/lean-leancents/bindings/python && uv build --wheel)
uv venv .venv
uv pip install --python .venv/bin/python /path/to/lean-leancents/bindings/python/dist/leancents-0.1.0-py3-none-any.whl
```

In `demo.py` (run with `.venv/bin/python demo.py`):

```python
import leancents

shares = leancents.allocate(leancents.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
assert shares is not None
print([leancents.format_money(p) for p in shares])
# ['USD 0.01', 'USD 0.00', ..., 'USD 0.09']
rate = leancents.mk_rate(825, 2)
print(leancents.format_money(leancents.percent(leancents.usd(200), rate, leancents.RoundingMode.halfEven))) # USD 0.16
```

### Rust (Cargo path dependency)

In `Cargo.toml`:

```toml
[package]
name = "demo"
version = "0.1.0"
edition = "2021"

[dependencies]
leancents = { path = "/path/to/lean-leancents/bindings/rust" }
```

In `src/main.rs` (run with `cargo run`):

```rust
use leancents::{allocate, format, mk_rate, percent, usd, Int, Nat, RoundingMode};

fn main() {
    let weights: Vec<Nat> = [1_u64, 1, 1, 1, 1, 1, 1, 1, 1, 91].into_iter().map(Nat::from).collect();
    let shares = allocate(usd(Int::from(10)), weights).expect("valid allocation");
    let formatted: Vec<String> = shares.into_iter().map(format).collect();
    println!("{formatted:?}");
    // ["USD 0.01", "USD 0.00", ..., "USD 0.09"]
    let tax = percent(usd(Int::from(200)), mk_rate(Nat::from(825_u64), Nat::from(2_u64)), RoundingMode::HalfEven);
    println!("{}", format(tax)); // USD 0.16
}
```

### Go (local module `replace`; requires Go 1.26+)

In `go.mod`:

```go
module example.com/demo

go 1.26

require github.com/conao3/lean-leancents/bindings/go v0.0.0

replace github.com/conao3/lean-leancents/bindings/go => /path/to/lean-leancents/bindings/go
```

In `main.go` (run with `go mod tidy && go run .`):

```go
package main

import (
	"fmt"
	"math/big"

	leancents "github.com/conao3/lean-leancents/bindings/go"
)

func main() {
	ten, err := leancents.Usd(big.NewInt(10))
	if err != nil {
		panic(err)
	}
	raw := []int64{1, 1, 1, 1, 1, 1, 1, 1, 1, 91}
	weights := make([]*big.Int, len(raw))
	for i, w := range raw {
		weights[i] = big.NewInt(w)
	}
	shares, err := leancents.Allocate(ten, weights)
	if err != nil || shares == nil {
		panic("allocation failed")
	}
	out := make([]string, len(*shares))
	for i, p := range *shares {
		out[i], err = leancents.Format(p)
		if err != nil {
			panic(err)
		}
	}
	fmt.Println(out)
	// [USD 0.01 USD 0.00 ... USD 0.09]
}
```

## Usage

```lean
import LeanCents
open LeanCents

#eval toString (usd 1234)                    -- "USD 12.34"
#eval toString (usd 150 + usd 250)           -- "USD 4.00"
#eval toString (jpy 500 - jpy 800)           -- "JPY -300"

-- usd 1 + jpy 1                             -- type error: no HAdd (Money USD) (Money JPY)

-- Even split: the remainder goes to the first parts.
#eval ((usd 10000).split 3).map (·.amount)                -- [3334, 3333, 3333]
#eval ((usd (-10000)).split? 3).map (·.map (·.amount))    -- some [-3334, -3333, -3333]
#eval ((usd 100).split? 0).isNone                          -- true
-- Weighted allocation: cumulative-ceiling differences keep the total and every share within 1 unit.
#eval ((usd 10000).allocate [50, 30, 20]).map (·.amount)            -- [5000, 3000, 2000]
#eval ((usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]).map (·.amount)
                                                                     -- [1, 0, 0, 0, 0, 0, 0, 0, 0, 9]
#eval ((usd 2).allocate [1, 1, 98]).map (·.amount)                   -- [1, 0, 1]
#eval ((usd 100).allocate [1, 1, 1]).map (·.amount)                  -- [34, 33, 33]
#eval ((usd 100).allocate? [0, 0]).isNone                            -- true
-- Percentages from decimal literals, without Float.
#eval ((usd 10000).percent 8.25 .halfEven).amount          -- 825

-- Division with explicit rounding.
#eval ((usd 5).divRound 2 .halfUp).amount                  -- 3
#eval ((usd 5).divRound 2 .halfEven).amount                -- 2
#eval ((usd (-5)).div? 2 .halfUp).map (·.amount)          -- some (-3)
#eval ((usd 5).div? 0 .halfUp).isNone                      -- true
```

`split m k h` and `divRound m d mode h` take a proof `h` that the divisor is
positive. For a literal divisor the proof is found automatically, so
`(usd 10000).split 3` is enough; `(usd 1).split 0` does not compile. For a
divisor only known at run time, pass the proof, or use the checked versions
`split?` and `div?`, which return `none` for `0`.

## Rounding

`divRound m d mode` divides `m` by `d > 0`. Rounding is applied to the
magnitude and the sign is put back, so both modes are symmetric around zero.

| mode       | non-tie | tie (exactly .5)      | examples                    |
|------------|---------|-----------------------|-----------------------------|
| `halfUp`   | nearest | away from zero        | 5/2 = 3, -5/2 = -3          |
| `halfEven` | nearest | to the even neighbour | 5/2 = 2, 7/2 = 4, -5/2 = -2 |

## Splitting

`split m k` returns `k` parts. Each part is `|m| / k`; the first `|m| % k`
parts get one extra minor unit. Negative amounts are split symmetrically, and
when `k` is larger than the amount the trailing parts are zero
(`usd 2` into 5 gives `[1, 1, 0, 0, 0]`).

Proved for every amount (zero and negative included) and every `k > 0`:

- `Money.total_split : total (m.split k h) = m`
- `Money.length_split : (m.split k h).length = k`
- `Money.split?_spec : m.split? k = some ps → total ps = m ∧ ps.length = k`
- `Money.split_neg : (-m).split k h = (m.split k h).map (-·)`
- `Money.divRound_neg : (-m).divRound d mode h = -(m.divRound d mode h)`
- `Money.divRound_exact : (⟨k * d⟩ : Money c).divRound d mode h = ⟨k⟩`
- `Money.split_fair`: any two parts differ by at most one minor unit (`natAbs ≤ 1`)
- `Money.split_nonneg`: a non-negative amount splits into non-negative parts
- `Money.split_eq_replicate_append`: the first `|m| % k` parts get `|m| / k + 1`, the rest `|m| / k`
- `Money.divRound_error : 2 * ((m.divRound d mode h).amount * d - m.amount).natAbs ≤ d`
- `Money.divRound_halfUp_tie`, `Money.divRound_halfEven_tie`: an exact half rounds away from
  zero (`halfUp`) or to the even neighbour (`halfEven`)
- `Money.total_allocate : total (m.allocate ws h) = m`
- `Money.length_allocate : (m.allocate ws h).length = ws.length`
- `Money.allocate?_spec : m.allocate? ws = some xs → total xs = m ∧ xs.length = ws.length`
- `Money.allocate_quota`: every share is strictly within one minor unit of its exact proportional
  share (`|p * W - m * w| < W`)
- `Money.allocate_neg`, `Money.allocate_nonneg`, `Money.allocate_zero_weight`: negative symmetry,
  non-negativity, and zero weight implies zero share
- `Money.percent_neg`: `(-m).percent r mode = -(m.percent r mode)`
- `Money.percent_error`: `2 * |(m.percent r mode).amount * (100 * 10 ^ r.exponent) - m.amount * r.mantissa| ≤ 100 * 10 ^ r.exponent`
- `Money.percent_one_hundred`, `Money.percent_100`: `m.percent 100 mode = m`

## Mutation audit

A separate Lake package under `audit/` runs
[leanassay](https://github.com/conao3/lean-leanassay) (pinned at
`c389ff7ba9d3734f2771d0a64c3ec238ed9cb799`) against `Money.divRound`,
`Money.split`, `Money.allocate`, and `Money.percent` without adding any
external dependency to the core `LeanCents` library:

```sh
nix develop -c make audit   # lake -d audit build --wfail
```

Results (84 mutants, 77 killed, 0 holes, 0 untested, 0 timed out):

| function | mutants | killed | equivalent | stillborn | holes |
|---|---:|---:|---:|---:|---:|
| `Money.divRound` | 50 | 47 | 2 | 1 | 0 |
| `Money.split` | 15 | 15 | 0 | 0 | 0 |
| `Money.allocate` | 11 | 11 | 0 | 0 | 0 |
| `Money.percent` | 8 | 4 | 0 | 4 | 0 |

Examples of real bugs caught by the specification theorems:

- Swapping the tie rule in `Money.divRound` (`≤ ↦ <` in `halfUp`, or swapping
  the `halfUp` and `halfEven` arms) still satisfies `divRound_neg`,
  `divRound_exact`, and `divRound_error`, and is caught specifically by
  `divRound_halfUp_tie` / `divRound_halfEven_tie`.
- Swapping the `++` operands in `Money.split` (putting remainder cents at the
  end instead of the start) still satisfies `total_split`, `length_split`,
  `split_neg`, and `split_fair`, and is caught specifically by
  `split_eq_replicate_append`.
- In `Money.allocate`, mutating the remaining-weight subtraction (`- ↦ +` or
  swapping operands) or using a naive sequential-remainder allocator that gives
  `[1, 1, 1, 1, 1, 1, 1, 1, 1, 1]` on `usd 10` with weights
  `[1, 1, 1, 1, 1, 1, 1, 1, 1, 91]` still preserves total and length, and is
  caught by `allocate_quota`.

Limitations: `#assay` uses bounded random sampling (not exhaustive proof), and
three proved theorems (`split_nonneg`, `length_allocate`, `allocate_nonneg`)
are omitted from `audit/Audit.lean`'s `using` lists because they hold
structurally across all generated syntactic body edits (and would trigger
leanassay's zero-kill warning under `--wfail`).

## Multi-language bindings (TypeScript, Python, Rust, Go)

`leanfran.toml` configures [leanfran](https://github.com/conao3/lean-leanfran)
(`v0.20.0`, pinned in `flake.nix` under `devShells.bindings` so the core
`LeanCents` library remains free of external Lake dependencies) to compile
`LeanCents.Bindings` directly into TypeScript, Python, Rust, and Go without
manual reimplementation:

```sh
nix develop -c make test-parity-lean               # run the 42 shared JSON parity cases in Lean (LeanCents.Bindings)
nix develop .#bindings -c make generate            # regenerate all 4 backends
nix develop .#bindings -c make check-generate      # verify generated files are up to date (including untracked files)
nix develop .#bindings -c make bootstrap-bindings  # install pinned TS (npm ci) and Python (uv.lock) dependencies
nix develop .#bindings -c make test-bindings       # bootstrap pinned deps, typecheck TS, and run parity tests + examples in all 4 languages
nix develop .#bindings -c make test-consumers      # build local packages and verify fresh Lean/TS/Python/Rust/Go downstream consumers
```

Prerequisites for a clean checkout: `nix develop .#bindings` supplies Lean 4,
`leanfran`, Node.js/npm, Python 3/`uv`, Rust/Cargo, Go, and GCC. The first run
requires network access to fetch the pinned packages declared in
`bindings/typescript/package-lock.json` (`npm ci`), `bindings/python/uv.lock`
(`uv sync --frozen --no-install-project`), `bindings/rust/Cargo.lock`
(`cargo --locked`), and `bindings/go/go.sum` (`go -mod=readonly`). Generated
files must remain byte-identical to `leanfran generate` output and must not be
hand-edited.

Each binding package under `bindings/{typescript,python,rust,go}` runs the same
shared fixture (`bindings/parity-cases.json` — 42 cases covering weighted
allocation including the `[1,...,1,91]` regression, equal split, rounding,
8.25% tax, arithmetic, currency mismatch, formatting, and arbitrary-precision
amounts beyond `i64`), plus language-specific boundary checks (Standard Schema
in TypeScript, Pydantic v2 in Python, unsigned `rt::Nat` in Rust, and `*big.Int`
non-negativity checks in Go) and a runnable example under `examples/`.

### Lean proofs vs. backend test coverage

- **Proved in Lean 4**: Universal (`∀`) properties of `Money c` (conservation,
  length, quota bound `|p * W - m * w| < W`, fairness, rounding error, tie
  rules, negative symmetry, zero-weight invariance, and compile-time currency /
  zero-divisor rejection) are machine-checked by Lean's kernel with only
  standard axioms (`propext`, `Quot.sound`, `Classical.choice`).
- **Tested in generated backends**: `LeanCents.Bindings` delegates every
  operation to those proved functions over a monomorphic `TaggedMoney` type and
  is compiled by `leanfran`. The generated TypeScript, Python, Rust, and Go code
  is validated by the shared parity suite, boundary tests, and regeneration
  checks; the `leanfran` compiler and host runtimes are part of the trusted
  computing base rather than formally verified by Lean.

## Development

```sh
nix develop -c make check                 # format check, lake build --wfail, leankeel, lake test
nix develop -c make test-parity-lean      # 42 shared JSON parity cases in Lean (LeanCents.Bindings)
nix develop -c make audit                 # leanassay mutation audit (separate audit/ package)
nix develop .#bindings -c make check-generate  # verify generated TS/Python/Rust/Go bindings have zero drift
nix develop .#bindings -c make test-bindings   # typecheck TS and run parity tests + examples in all 4 languages
nix develop .#bindings -c make test-consumers  # build local packages and run fresh Lean/TS/Python/Rust/Go consumers
nix build                                 # build and test core Lean package in Nix
nix run                                   # run the test driver
```

GitHub Actions (`.github/workflows/ci.yml`) runs both jobs on every push to
`master` and every pull request: `check` (`make check`, `make test-parity-lean`,
`nix build`) and `bindings` (`make check-generate`, `make test-bindings`,
`make test-consumers`).

Without Nix, `lake build` and `lake test` work with Lean `v4.35.0`.

`lake test` builds the `leancents_test` driver. While building, it checks the
cases with `#guard` and `decide`, checks with `fail_if_success` and
`#guard_msgs` that mixing currencies and zero divisors do not type-check, and
checks with `#print axioms` that the theorems use only `propext`,
`Quot.sound` and `Classical.choice` (no `sorry`, no custom axioms, no
`native_decide`). The driver then runs the same cases at runtime and exits
non-zero on failure. leankeel checks the sources for `sorry`, custom or
non-standard axioms, `unsafe`, `@[extern]` and `@[implemented_by]`.

See `AGENTS.md` for the proof scope and the full check list.

## License

Apache-2.0. See `LICENSE`.
