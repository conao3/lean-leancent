<p align="center">
  <img src="docs/assets/banner.png" alt="leancent: Type-safe money with proven split totals in Lean 4" width="880">
</p>

<p align="center"><strong>Type-safe money with proven split totals in Lean 4</strong></p>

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
  <a href="#splitting">Splitting</a> |
  <a href="#multi-language-bindings-typescript-python-rust-go">Bindings</a> |
  <a href="#development">Development</a> |
  <a href="#license">License</a>
</p>

# leancent

Type-safe money for Lean 4. An amount is a signed integer number of minor
units (cents, yen), and the currency is part of the type, so mixing USD and
JPY is a compile-time error. Splitting is proved to conserve the total.

Try it in your browser at [sample.conao3.com/leancent/](https://sample.conao3.com/leancent/).

The name pairs `lean` with `cents`, though each currency uses its own minor unit
(cents for `USD`, yen for `JPY`).

Requires Lean `v4.35.0` (see `lean-toolchain`). No dependencies beyond Lean's
standard library.

## The $100 problem

Split $100 three ways. Each share is $33.333..., and rounding every share to
$33.33 pays out only $99.99: one cent disappears. leancent counts in cents and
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

Add this to `lakefile.toml`, run `lake update`, then `import Leancent`:

```toml
[[require]]
name = "leancent"
git = "https://github.com/conao3/lean-leancent"
rev = "v0.2.0"
```

Install the bindings with your language's package manager.

| Language | Install |
| --- | --- |
| TypeScript | `npm install leancent` |
| Python 3.12+ | `uv add leancent` or `pip install leancent` |
| Rust | `cargo add leancent` |
| Go 1.26+ | `go get github.com/conao3/lean-leancent/bindings/go@v0.2.0` |

## Usage

```lean
import Leancent
open Leancent

#eval toString (usd 1234)                    -- "USD 12.34"
#eval toString (usd 150 + usd 250)           -- "USD 4.00"
#eval toString (jpy 500 - jpy 800)           -- "JPY -300"

-- usd 1 + jpy 1                             -- type error: no HAdd (Money USD) (Money JPY)

-- Even split: the remainder goes to the first parts.
#eval ((usd 10000).split 3).map (·.amount)                -- [3334, 3333, 3333]
#eval ((usd (-10000)).split? 3).map (·.map (·.amount))    -- some [-3334, -3333, -3333]
#eval ((usd 100).split? 0).isNone                          -- true
-- Weighted allocation: cumulative-ceiling differences keep the total and every share within 1 unit.
-- Note: allocate distributes remainder units across cumulative thresholds rather than front-loading:
-- (usd 2).allocate [1, 1, 1, 1] = [1, 0, 1, 0], whereas (usd 2).split 4 = [1, 1, 0, 0].
#eval ((usd 10000).allocate [50, 30, 20]).map (·.amount)            -- [5000, 3000, 2000]
#eval ((usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]).map (·.amount)
                                                                     -- [1, 0, 0, 0, 0, 0, 0, 0, 0, 9]
#eval ((usd 2).allocate [1, 1, 98]).map (·.amount)                   -- [1, 0, 1]
#eval ((usd 2).allocate [1, 1, 1, 1]).map (·.amount)                 -- [1, 0, 1, 0]
#eval ((usd 100).allocate? [0, 0]).isNone                            -- true

-- Exact rational scaling / proration (exact product, rounded once):
-- $100 for 17/31 of a month is $54.84 (not $54.91 from rounding daily first).
#eval ((usd 10000).mulDiv 17 31 .halfEven).amount          -- 5484
#eval ((usd 10000).mulDiv? 17 0 .halfEven).isNone          -- true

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
- `Money.total_take_allocate`: exact prefix sum for every `k : Nat`, pinning the deterministic
  order of weighted allocation (for example `(usd 2).allocate [1, 1, 1, 1] = [1, 0, 1, 0]`,
  unlike `(usd 2).split 4 = [1, 1, 0, 0]`)
- `Money.allocate_neg`, `Money.allocate_nonneg`, `Money.allocate_zero_weight`: negative symmetry,
  non-negativity, and zero weight implies zero share
- `Money.mulDiv_neg`, `Money.mulDiv_error`, `Money.mulDiv_exact`, `Money.mulDiv?_zero`,
  `Money.mulDiv?_pos`: sign symmetry, scaled half-unit error bound, exact divisibility, and
  checked zero-denominator rejection for exact rational scaling (`m * num / den` rounded once)
- `Money.percent_neg`, `Money.percent_error`, `Money.percent_one_hundred`, `Money.percent_100`,
  `Money.percent_eq_mulDiv`: percentage sign symmetry, nearest-unit rounding bound in scaled
  integers, 100% identity, and definitional equivalence to `Money.mulDiv`
- `Money.total_amount`, `Bindings.total?_eq_some_iff`, `Bindings.total?_eq_none_iff`: stack-safe
  linear folds match their mathematical sums and reject any currency mismatch
- `Bindings.add?_spec`, `Bindings.sub?_spec`: tagged arithmetic succeeds exactly for matching
  currencies and keeps the tag
- `Bindings.div?_eq`, `Bindings.mulDiv?_eq`, `Bindings.split?_eq`, `Bindings.allocate?_eq`,
  `Bindings.percent_eq`: each tagged operation is the `Money c` operation on the same amount,
  tagged with the input currency
- `Bindings.div?_eq_none_iff`, `Bindings.mulDiv?_eq_none_iff`, `Bindings.split?_eq_none_iff`,
  `Bindings.allocate?_eq_none_iff`: `none` exactly for `d = 0`, `den = 0`, `k = 0`, and
  `ws.sum = 0`
- `Bindings.div?_spec`, `Bindings.mulDiv?_spec`, `Bindings.percent_spec`: results keep the input
  currency and stay within half a minor unit of the exact quotient
- `Bindings.split?_spec`, `Bindings.allocate?_spec`: every part keeps the input currency, the
  part count is `k` (or one per weight), the amounts sum to the input, split parts differ by at
  most one minor unit, and each allocated share satisfies `|p * W - m * w| < W`
- `Bindings.percent_eq_mulDiv?`, `Bindings.percent_100`: tagged `percent` equals the checked
  multiply-divide by `mantissa / (100 * 10 ^ exponent)`, and 100% is the identity

## Mutation audit

A separate Lake package under `audit/` runs
[leanassay](https://github.com/conao3/lean-leanassay) (pinned at
`da091b2d76c449ecb2894de1e7f9650c5a2edb0f`) against `Money.divRound`,
`Money.split`, `Money.allocate`, `Money.percent`, `Money.mulDiv`, and seven
`Bindings` operations (`add?`, `sub?`, `div?`, `mulDiv?`, `split?`,
`allocate?`, `percent`) without adding any external dependency to the core
`Leancent` library:

```sh
nix develop -c make audit   # lake -d audit build --wfail
```

Results (116 mutants, 109 killed, 2 equivalent, 5 stillborn, 0 holes, 0 untested, 0 timed out):

| function | mutants | killed | equivalent | stillborn | holes |
|---|---:|---:|---:|---:|---:|
| `Money.divRound` | 50 | 47 | 2 | 1 | 0 |
| `Money.split` | 15 | 15 | 0 | 0 | 0 |
| `Money.allocate` | 13 | 13 | 0 | 0 | 0 |
| `Money.percent` | 8 | 4 | 0 | 4 | 0 |
| `Money.mulDiv` | 2 | 2 | 0 | 0 | 0 |
| `Bindings.add?` | 8 | 8 | 0 | 0 | 0 |
| `Bindings.sub?` | 10 | 10 | 0 | 0 | 0 |
| `Bindings.div?` | 2 | 2 | 0 | 0 | 0 |
| `Bindings.mulDiv?` | 2 | 2 | 0 | 0 | 0 |
| `Bindings.split?` | 2 | 2 | 0 | 0 | 0 |
| `Bindings.allocate?` | 2 | 2 | 0 | 0 | 0 |
| `Bindings.percent` | 2 | 2 | 0 | 0 | 0 |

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
  swapping operands) breaks the allocation logic and is caught by the theorems
  in `audit/Audit.lean`. Separately, a naive sequential-remainder allocator
  that gives `[1, 1, 1, 1, 1, 1, 1, 1, 1, 1]` on `usd 10` with weights
  `[1, 1, 1, 1, 1, 1, 1, 1, 1, 91]` still preserves total and length, and is
  caught by `allocate_quota`.

Limitations: `#assay` uses bounded random sampling (not exhaustive proof), and
three proved theorems (`split_nonneg`, `length_allocate`, `allocate_nonneg`)
are omitted from `audit/Audit.lean`'s `using` lists because they hold
structurally across all generated syntactic body edits (and would trigger
leanassay's zero-kill warning under `--wfail`). The five delegating `Bindings`
operations are single calls to private currency-lifting helpers, so leanassay
generates only whole-body replacement mutants for them; their `_eq` and
`_eq_none_iff` theorems kill those mutants, while the `_spec` theorems take a
`= some` hypothesis that random inputs rarely satisfy.

## Development

### Multi-language bindings (TypeScript, Python, Rust, Go)

`leanfran.toml` configures [leanfran](https://github.com/conao3/lean-leanfran)
(`v0.20.0`, pinned in `flake.nix` under `devShells.bindings` so the core
`Leancent` library remains free of external Lake dependencies) to compile
`Leancent.Bindings` directly into TypeScript, Python, Rust, and Go without
manual reimplementation:

```sh
nix develop -c make test-parity-lean               # run the 56 shared JSON parity cases in Lean (Leancent.Bindings)
nix develop .#bindings -c make generate            # regenerate all 4 backends
nix develop .#bindings -c make check-generate      # verify generated files are up to date (including untracked files)
nix develop .#bindings -c make bootstrap-bindings  # install pinned TS (npm ci) and Python (uv.lock) dependencies
nix develop .#bindings -c make test-bindings       # bootstrap pinned deps, typecheck TS, and run parity tests + examples in all 4 languages
nix develop .#bindings -c make test-diff           # compare 900 seeded random cases from Leancent.Bindings against all 4 languages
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
shared fixture (`bindings/parity-cases.json` — 56 cases across 8 categories
covering weighted allocation including the `[1,...,1,91]` regression, equal
split, rounding, `mulDiv` proration including `$100 × 17/31 = $54.84` vs
daily-rounded `$54.91`, 8.25% tax, arithmetic, currency mismatch, formatting,
and arbitrary-precision amounts beyond `i64`), plus 4096-item stack-safety tests
with ordinary runtime settings (including Python caller recursion-limit
preservation across `import leancent`), language-specific boundary checks
(Standard Schema in TypeScript, Pydantic v2 in Python, unsigned `rt::Nat` in
Rust, and `*big.Int` non-negativity checks in Go), and a runnable example under
`examples/`.

`make test-diff` runs `lake exe leancent_diffgen` (`DiffMain.lean`), which
draws inputs from a splitmix64 generator and writes them with the outputs of
`Leancent.Bindings` to `build/diff-cases.json`. The default is seed
`20261220` and 100 cases for each of `add`, `sub`, `allocate`, `split`, `div`,
`mulDiv`, `percent`, `total`, and `format` (900 cases). Each operation starts
with fixed edge cases (zero divisors, empty and all-zero weights, currency
mismatches, zero, amounts beyond 64 bits), and the random inputs mix signs,
zero weights, mismatched currencies, and 128-bit magnitudes. The TypeScript,
Python, Rust, and Go runners (`test/diff.ts`, `tests/diff_runner.py`,
`tests/diff.rs`, `internal/diff`) call the public API of each package, compare
currencies and amounts of every case, and fail on any mismatch or on a
declared/actual per-operation count mismatch:

```sh
nix develop .#bindings -c make test-diff                   # seed 20261220, 900 cases
nix develop .#bindings -c make test-diff DIFF_SEED=42      # another seed (or LEANCENT_DIFF_SEED=42)
nix develop .#bindings -c make test-diff DIFF_PER_OP=1000  # 9000 cases
```

```text
TypeScript: 900/900 differential cases match Lean (seed 20261220, 9 operations x 100)
Python: 900/900 differential cases match Lean (seed 20261220, 9 operations x 100)
Rust: 900/900 differential cases match Lean (seed 20261220, 9 operations x 100)
Go: 900/900 differential cases match Lean (seed 20261220, 9 operations x 100)
```

### Lean proofs vs. backend test coverage

- **Proved in Lean 4**: Universal (`∀`) properties of `Money c` (conservation,
  length, quota bound `|p * W - m * w| < W`, deterministic prefix totals,
  fairness, rounding error, tie rules, proration `mulDiv`, negative symmetry,
  zero-weight invariance, stack-safe fold equivalence, and compile-time currency /
  zero-divisor rejection) are machine-checked by Lean's kernel with only
  standard axioms (`propext`, `Quot.sound`, `Classical.choice`).
- **Tested in generated backends**: `Leancent.Bindings` exposes a monomorphic
  `TaggedMoney` facade (delegating to the proved `Money c` operations, with
  `total?` using a proved single-pass streaming fold) compiled by `leanfran`.
  The generated TypeScript, Python, Rust, and Go code is validated by the 56-case
  shared parity suite and the 900-case seeded random differential suite
  (both checking amounts and currencies), 4096-item
  stack-safety tests, boundary tests, consumer smoke tests, and regeneration
  checks; the `leanfran` compiler and host runtimes are part of the trusted
  computing base rather than formally verified by Lean.

### Core checks and CI

```sh
nix develop -c make check                 # format check, lake build --wfail, leankeel, lake test
nix develop -c make test-parity-lean      # 56 shared JSON parity cases in Lean (Leancent.Bindings)
nix develop -c make audit                 # leanassay mutation audit (separate audit/ package)
nix develop .#bindings -c make check-generate  # verify generated TS/Python/Rust/Go bindings have zero drift
nix develop .#bindings -c make test-bindings   # typecheck TS and run parity tests + examples in all 4 languages
nix develop .#bindings -c make test-diff       # seeded random differential test of Lean against all 4 languages
nix develop .#bindings -c make test-consumers  # build local packages and run fresh Lean/TS/Python/Rust/Go consumers
nix build                                 # build and test core Lean package in Nix
nix run                                   # run the test driver
```

GitHub Actions (`.github/workflows/ci.yml`) runs both jobs on every push to
`master` and every pull request: `check` (`make check`, `make test-parity-lean`,
`nix build`) and `bindings` (`make check-generate`, `make test-bindings`,
`make test-diff`, `make test-consumers`).

Without Nix, `lake build` and `lake test` work with Lean `v4.35.0`.

`lake test` builds the `leancent_test` driver. While building, it checks the
cases with `#guard` and `decide`, checks with `fail_if_success` and
`#guard_msgs` that mixing currencies and zero divisors do not type-check, and
checks with `#print axioms` that the theorems use only `propext`,
`Quot.sound` and `Classical.choice` (no `sorry`, no custom axioms, no
`native_decide`). The driver then runs the same cases at runtime and exits
non-zero on failure. leankeel checks the sources for `sorry`, custom or
non-standard axioms, `unsafe`, `@[extern]` and `@[implemented_by]`.

See `AGENTS.md` for the proof scope and the full check list.

### Testing a local checkout

**Prerequisites**: Nix with flakes (`nix develop .#bindings` supplies Lean 4,
`leanfran`, Node.js/npm, TypeScript `tsc`, Python 3.12+/`uv`, Rust/Cargo, Go,
and GCC) plus network access on first run to fetch pinned host dependencies.

**One-command clean-checkout demo** (builds local packages and runs fresh
external consumers for Lean, TypeScript, Python, Rust, and Go):

```sh
git clone https://github.com/conao3/lean-leancent && cd lean-leancent && nix develop .#bindings -c make test-consumers
```

Or use any language individually from a local clone at `/path/to/lean-leancent`
(commands below assume you are inside `nix develop .#bindings` or have the
matching language toolchain installed):

#### Lean 4 (Lake path dependency)

In `lakefile.toml` (with `lean-toolchain` matching `leanprover/lean4:v4.35.0`):

```toml
name = "demo"
defaultTargets = ["demo"]

[[require]]
name = "leancent"
path = "/path/to/lean-leancent"

[[lean_exe]]
name = "demo"
root = "Main"
```

In `Main.lean`:

```lean
import Leancent
open Leancent

def main : IO Unit := do
  let shares := (usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91] (by decide)
  IO.println (shares.map Money.format)
  -- [USD 0.01, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.00, USD 0.09]
```

Run with `lake build --wfail && lake exe demo`.

#### TypeScript (local npm tarball; tested with Node.js v24.22.3 and `tsc` 7.0.2)

```sh
(cd /path/to/lean-leancent/bindings/typescript && npm ci && npm run build && npm pack)
npm init -y && npm pkg set type=module
npm install /path/to/lean-leancent/bindings/typescript/leancent-*.tgz
```

In `demo.ts` (type-check and run with
`tsc --noEmit --strict --target ES2022 --module NodeNext --moduleResolution NodeNext --skipLibCheck demo.ts && node demo.ts`).
The package depends on `fast-check` because the `leanfran/runtime` type
declarations import its types; running the code does not load it, but `tsc`
with `skipLibCheck: false` needs it:

```ts
import { allocate, format, mkRate, percent, usd } from "leancent"

const shares = allocate(usd(10n), [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n])!
console.log(shares.map(format))
// [ 'USD 0.01', 'USD 0.00', ..., 'USD 0.09' ]
console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfEven"))) // USD 0.16
console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfUp")))   // USD 0.17
```

#### Python (local wheel; requires Python >= 3.12 + `uv`)

```sh
(cd /path/to/lean-leancent/bindings/python && uv build --wheel)
uv venv .venv
uv pip install --python .venv/bin/python /path/to/lean-leancent/bindings/python/dist/leancent-*-py3-none-any.whl
```

In `demo.py` (run with `.venv/bin/python demo.py`):

```python
import leancent

shares = leancent.allocate(leancent.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
assert shares is not None
print([leancent.format_money(p) for p in shares])
# ['USD 0.01', 'USD 0.00', ..., 'USD 0.09']
rate = leancent.mk_rate(825, 2)
print(leancent.format_money(leancent.percent(leancent.usd(200), rate, leancent.RoundingMode.halfEven))) # USD 0.16
```

#### Rust (Cargo path dependency)

In `Cargo.toml`:

```toml
[package]
name = "demo"
version = "0.1.0"
edition = "2021"

[dependencies]
leancent = { path = "/path/to/lean-leancent/bindings/rust" }
```

In `src/main.rs` (run with `cargo run`):

```rust
use leancent::{allocate, format, mk_rate, percent, usd, Int, Nat, RoundingMode};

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

#### Go (local module `replace`; requires Go 1.26+)

In `go.mod`:

```go
module example.com/demo

go 1.26

require github.com/conao3/lean-leancent/bindings/go v0.0.0

replace github.com/conao3/lean-leancent/bindings/go => /path/to/lean-leancent/bindings/go
```

In `main.go` (run with `go mod tidy && go run .`):

```go
package main

import (
	"fmt"
	"math/big"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

func main() {
	ten, err := leancent.Usd(big.NewInt(10))
	if err != nil {
		panic(err)
	}
	raw := []int64{1, 1, 1, 1, 1, 1, 1, 1, 1, 91}
	weights := make([]*big.Int, len(raw))
	for i, w := range raw {
		weights[i] = big.NewInt(w)
	}
	shares, err := leancent.Allocate(ten, weights)
	if err != nil || shares == nil {
		panic("allocation failed")
	}
	out := make([]string, len(*shares))
	for i, p := range *shares {
		out[i], err = leancent.Format(p)
		if err != nil {
			panic(err)
		}
	}
	fmt.Println(out)
	// [USD 0.01 USD 0.00 ... USD 0.09]
}
```

## Release

After configuring Trusted Publishers for npm (environment `npm`), PyPI
(environment `pypi`), and crates.io (no environment), run the workflow from
`master`. Choose `patch`, `minor`, or `major` for the version bump.

```sh
gh workflow run release.yml --repo conao3/lean-leancent --ref master -f version_bump=patch
```

The workflow checks the packages, pushes the version commit and both tags
(`v<version>` and `bindings/go/v<version>`) atomically, publishes the three
packages, then creates a GitHub Release. If publishing fails after tagging,
rerun the failed jobs to retry the same version.

## License

Apache-2.0. See `LICENSE`.
