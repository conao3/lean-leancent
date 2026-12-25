# Development

- `Leancent/Basic.lean`: currencies, `Money`, same-currency arithmetic and formatting.
- `Leancent/Rounding.lean`: `Money.divRound`, `Money.div?`, `Money.mulDiv`, and `Money.mulDiv?`
  with `halfEven` and `halfUp`.
- `Leancent/Split.lean`: `Money.split` and `Money.split?` with the conservation proofs.
- `Leancent/Allocate.lean`: `Money.allocate` and `Money.allocate?` by natural-number weights
  (stack-safe linear folds, quota and prefix-order proofs).
- `Leancent/Percent.lean`: `Rate` (decimal literals such as `8.25`) and `Money.percent`.
- `Leancent/Bindings.lean`: monomorphic `TaggedMoney` facade for `leanfran generate` (TypeScript,
  Python, Rust, Go); operations delegate to `Money c` except `total?`, which uses a proved
  single-pass streaming fold.
- `Tests/` and `TestMain.lean`: compile-time checks (`#guard`, `decide`, `fail_if_success`,
  `#guard_msgs`, `#print axioms`) and the runtime driver (`leancent_test`) run by `lake test`.
- `ParityMain.lean`: `leancent_parity`, which evaluates `bindings/parity-cases.json` directly
  against `Leancent.Bindings` (`make test-parity-lean` and `nix build`).
- `audit/`: separate Lake package running leanassay mutation checks (`make audit`).
- `bindings/`: leanfran-generated TypeScript, Python, Rust, and Go bindings, examples, and shared
  parity tests (`bindings/parity-cases.json`), configured by `leanfran.toml`.
- `DiffMain.lean`: `leancent_diffgen`, which writes seeded random inputs and the
  `Leancent.Bindings` outputs for the differential runners under `bindings/` (`make test-diff`).
- `scripts/`:
  - `bump-version.sh` updates `README.md`, `lakefile.toml`, and binding manifests/locks.
  - `check-metadata.sh` verifies `lean --version`, `lean-toolchain`, `audit/lean-toolchain`, the Lean
    version in `README.md`, 4-language manifest metadata/license parity, lockfile versions, and one
    leanfran version across the bindings and `site/`.
  - `test-tools.sh` (`make test-tools`) checks that `check-metadata.sh`, `leancent_diffgen`, and
    `leancent_parity` reject bad input.
  - `test-consumers.sh` exercises 5 fresh downstream consumers plus the `README.md` Quick start
    snippets, writing clean current-version artifacts `.tgz`, `.whl`, and `SHA256SUMS` to
    `build/packages/`.
- `site/`: the public calculator for `https://s.conao3.com/tools/money-split/`, which runs
  `bindings/typescript/src`. See [its README](site/README.md). Run
  `nix develop -c make site-check site-browser-test` after changing it or regenerating the bindings.
  Do not use U+00B7, U+30FB, or U+2014 in its text.

Use the Lean version pinned in `lean-toolchain` and keep the library free of external Lake
dependencies. Keep the helpers that accept a zero divisor (`splitNat`, `splitInt`,
`RoundingMode.roundNat`, `RoundingMode.roundInt`, `allocGo`, `allocNat`, `allocInt`) and their
lemmas `private`, so that callers only reach them through `Money.split`, `Money.divRound` and
`Money.allocate`, which demand positive divisors or weight sums.

## Verification

Run `nix develop -c make check` and `nix build` before committing.

- `make check`: `treefmt --ci`, `scripts/check-metadata.sh`, `lake build --wfail`, leankeel,
  `lake test`, the shared Lean parity suite, and `scripts/test-tools.sh`.
- leankeel checks the library, tests, `ParityMain.lean`, and `DiffMain.lean` under the six deny rules
  in `leankeel.toml` (`hasSorry`, `customAxiom`, `nonStandardAxiom`, `unsafeDecl`, `externDecl`,
  `implementedBy`).
- `lake test` builds `Tests`, which fails the build when a case, a type-error check or an axiom
  check fails, then runs the runtime cases.
- `nix build` builds `Leancent`, `leancent_test`, and `leancent_parity`, then runs `lake test` and
  `leancent_parity bindings/parity-cases.json`; `nix run` runs the test driver.
- `nix flake check` checks formatting with nixfmt.
- `make test-parity-lean`: builds `leancent_parity` (`ParityMain.lean`) and evaluates all 81
  shared JSON cases in `bindings/parity-cases.json` directly against `Leancent.Bindings`
  (authoritative check of amounts, currencies, category counts, case names, and semantic input
  uniqueness; host suites additionally check category counts and named-case uniqueness).
- Bindings workflow (inside `nix develop .#bindings`, which provides Lean 4, `leanfran`, Node.js/npm,
  TypeScript (`tsc`), Python 3/`uv`, Rust/Cargo, Go, and GCC; first run needs network access for
  pinned registries):
  - `make bootstrap-bindings`: installs pinned TypeScript (`npm ci` from `package-lock.json`) and
    Python (`uv sync --frozen --no-install-project` from `uv.lock`) dependencies.
  - `make test-bindings`: runs `bootstrap-bindings`, TypeScript `tsc --noEmit`, parity tests, and
    examples in all four languages (`cargo --locked` and `go -mod=readonly` enforce `Cargo.lock`
    and `go.sum`).
  - `make test-diff`: builds `leancent_diffgen`, writes `build/diff-cases.json` (seed `20261220`,
    100 cases for each of the 13 operations; override with `DIFF_SEED=N` or `LEANCENT_DIFF_SEED=N`
    and `DIFF_PER_OP=N`), and runs the TypeScript (`test/diff.ts`), Python
    (`tests/diff_runner.py`), Rust (`cargo test --test diff`, excluded from plain `cargo test`), and
    Go (`internal/diff`) runners through each public API. Every runner compares currencies and
    amounts and fails on any mismatch or per-operation count mismatch. Keep
    `bindings/parity-cases.json` as the fixed reference suite.
  - `make check-generate`: runs `leanfran generate` and fails on either modified or untracked files
    under the generated directories. Do not hand-edit generated files.
  - `make test-consumers`: runs `scripts/test-consumers.sh` to build local packages, recreate
    `build/packages/` (`leancent-<version>.tgz`, `leancent-<version>-py3-none-any.whl`,
    `SHA256SUMS`), and verify fresh external consumers plus the `README.md` Quick start snippets
    for Lean (Lake path dependency), TypeScript (npm tarball + `tsc`), Python (wheel), Rust (Cargo
    path dependency), and Go (local module `replace`).
  - The TypeScript package keeps `fast-check` in `dependencies`: the `leanfran/runtime` type
    declarations import its types, so the consumer's `tsc` with `skipLibCheck: false` fails
    without it, although running the code never loads it.
- GitHub Actions (`.github/workflows/ci.yml`) runs on `master` pushes and pull requests with four
  jobs: `check` (`nix develop --command make check` (including Lean parity),
  `nix build`), `audit` (`nix develop --command make audit`), and `bindings`
  (`nix develop .#bindings --command make check-generate`, `make test-bindings`,
  `make test-diff` (fixed and run-number seeds), `make test-consumers`), and `site`
  (`make site-check site-browser-test`). A new push to a pull request cancels its earlier run.
- The manual `.github/workflows/deploy.yml` runs the site checks with read-only access, then pushes
  `master` to the `deploy` branch in a separate job. `.github/workflows/actions.lock` pins the
  actions of every workflow.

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

## Proof scope

Proved for every amount and every positive divisor:

- `Money.total_split`, `Money.length_split`, `Money.split?_spec`: a split keeps the total and has
  exactly `k` parts.
- `Money.split_neg`: splitting `-m` negates every part, zero included.
- `Money.divRound_neg`: both rounding modes are symmetric around zero.
- `Money.divRound_exact`: an exact multiple divides exactly in both modes.
- `Money.split?_zero`, `Money.div?_zero`, `Money.split?_pos`, `Money.div?_pos`: the checked
  versions reject `0` and match `Money.split` and `Money.divRound` on positive divisors.
- `Money.split_fair`, `Money.split_nonneg`, `Money.split_eq_replicate_append`: parts differ by
  at most 1, keep the sign of a non-negative amount, and the remainder goes to the first parts.
- `Money.divRound_error`: `2 * |result * d - m| ≤ d` in both modes (nearest value).
- `Money.divRound_halfUp_tie`, `Money.divRound_halfEven_tie`: the tie rule of each mode.
- `Money.total_allocate`, `Money.length_allocate`, `Money.allocate?_spec`: an allocation keeps
  the total and has one part per weight, for every amount and weights with a positive sum.
- `Money.allocate_quota`, `Money.total_take_allocate`, `Money.allocate_neg`,
  `Money.allocate_nonneg`, `Money.allocate_zero_weight`: every allocated share is strictly within
  one minor unit of its exact proportional share (`|p * W - m * w| < W`), every prefix sum is
  pinned deterministically, negation is symmetric, non-negative amounts stay non-negative, and zero
  weights receive `0`.
- `Money.allocate?_nil`, `Money.allocate?_zero_sum`, `Money.allocate?_pos`: the checked version
  rejects empty and all-zero weight lists and matches `Money.allocate` on positive weight sums.
- `Money.mulDiv_neg`, `Money.mulDiv_error`, `Money.mulDiv_exact`, `Money.mulDiv?_zero`,
  `Money.mulDiv?_pos`: exact product rounded once via `divRound`, with scaled half-unit error,
  sign symmetry, exact divisibility, and checked zero-denominator rejection.
- `Money.percent_neg`, `Money.percent_error`, `Money.percent_one_hundred`, `Money.percent_100`,
  `Money.percent_eq_mulDiv`: percentage sign symmetry, nearest-unit rounding bound in scaled
  integers, 100% identity, and definitional equivalence to `Money.mulDiv`.
- `Money.total_amount`, `Bindings.total?_eq_some_iff`, `Bindings.total?_eq_none_iff`: stack-safe
  linear folds match their mathematical sums and reject any currency mismatch.
- `Bindings.add?_spec`, `Bindings.sub?_spec`: tagged arithmetic succeeds exactly for matching
  currencies and keeps the tag.
- `Bindings.div?_eq`, `Bindings.mulDiv?_eq`, `Bindings.split?_eq`, `Bindings.allocate?_eq`,
  `Bindings.percent_eq`: each tagged operation is the `Money c` operation on the same amount,
  tagged with the input currency.
- `Bindings.div?_eq_none_iff`, `Bindings.mulDiv?_eq_none_iff`, `Bindings.split?_eq_none_iff`,
  `Bindings.allocate?_eq_none_iff`: the checked operations return `none` exactly for a zero
  divisor, a zero denominator, a zero-way split, or a zero weight sum.
- `Bindings.div?_spec`, `Bindings.mulDiv?_spec`, `Bindings.percent_spec`,
  `Bindings.split?_spec`, `Bindings.allocate?_spec`: successful results keep the input currency
  and carry the delegated error bounds, part counts, total preservation, split fairness, and
  allocation quota.
- `Bindings.percent_eq_mulDiv?`, `Bindings.percent_100`: tagged `percent` equals the checked
  multiply-divide by `mantissa / (100 * 10 ^ exponent)`, and 100% is the identity.
- `Bindings.mkMoney_eq`, `Bindings.mkMoney_spec`, `Bindings.usd_eq`, `Bindings.usd_spec`,
  `Bindings.jpy_eq`, `Bindings.jpy_spec`, `Bindings.zero_eq`, `Bindings.zero_spec`,
  `Bindings.neg_eq`, `Bindings.neg_spec`, `Bindings.neg_neg`, `Bindings.format_eq`,
  `Bindings.mkRate_eq`, `Bindings.mkRate_spec`, `Bindings.currencyCode_eq`,
  `Bindings.currencyDecimals_eq`: constructors, negation involution, formatting, and currency
  metadata projections match the underlying `Currency`, `Money`, and `Rate` definitions.

These properties are also tested in `Tests/Cases.lean` and `Tests/Static.lean`.

## Mutation audit

A separate Lake package in `audit/` runs [leanassay](https://github.com/conao3/lean-leanassay)
(pinned at `da091b2d76c449ecb2894de1e7f9650c5a2edb0f` in `audit/lakefile.toml` and
`audit/lake-manifest.json`, keeping the core library free of external dependencies) via
`nix develop -c make audit` (`lake -d audit build --wfail`):

- `Money.divRound`, `Money.split`, `Money.allocate`, `Money.percent`, and `Money.mulDiv` carry
  their arithmetic/branching logic directly in their public bodies so `#assay` mutates the real
  implementations while all zero-divisor helpers (`roundNat`, `roundInt`, `splitNat`, `splitInt`,
  `allocGo`, `allocNat`, `allocInt`) remain `private`.
- All twelve `#assay` commands live in a single module (`audit/Audit.lean`) with
  `set_option assay.failOnHole true` so derived `Repr`/`DecidableEq`/`Arbitrary`/`Shrinkable`
  instances are generated once without cross-file clashes.
- Results: 116 mutants total (109 killed, 2 equivalent, 5 stillborn, 0 holes, 0 untested,
  0 timed out):
  - `Money.divRound`: 50 mutants (47 killed, 2 equivalent, 1 stillborn)
  - `Money.split`: 15 mutants (15 killed)
  - `Money.allocate`: 13 mutants (13 killed)
  - `Money.percent`: 8 mutants (4 killed, 0 equivalent, 4 stillborn)
  - `Money.mulDiv`: 2 mutants (2 killed)
  - `Bindings.add?`: 8 mutants (8 killed)
  - `Bindings.sub?`: 10 mutants (10 killed)
  - `Bindings.div?`, `Bindings.mulDiv?`, `Bindings.split?`, `Bindings.allocate?`,
    `Bindings.percent`: 2 mutants each (all killed)
- The `add?` and `sub?` audits check that mismatched currencies fail and that successful results
  have the correct currency and amount. The five delegating operations are single calls to
  private currency-lifting helpers, so leanassay generates only whole-body replacement mutants;
  their `_eq` and `_eq_none_iff` theorems kill them, and the `_spec` theorems report `?` because
  random inputs rarely satisfy their `= some` hypotheses. The generator and language runtimes are
  outside the Lean proofs and are checked by the parity and differential suites.
- Three proved theorems (`Money.split_nonneg`, `Money.length_allocate`, `Money.allocate_nonneg`)
  are omitted from the `using` lists because they hold structurally for every generated body edit
  and would trigger leanassay's zero-kill warning under `--wfail`.
- Representative defects caught specifically by the tie, order, and quota theorems:
  - Swapping the tie rule in `Money.divRound` (`≤ ↦ <` in `halfUp`, or swapping `halfUp` and
    `halfEven`) still satisfies `divRound_neg`, `divRound_exact`, and `divRound_error`, and is
    killed by `divRound_halfUp_tie` / `divRound_halfEven_tie`.
  - Swapping the `++` operands in `Money.split` (placing remainder units last instead of first)
    still satisfies `total_split`, `length_split`, `split_neg`, and `split_fair`, and is killed by
    `split_eq_replicate_append`.
  - Mutating remaining-weight subtraction in `Money.allocate` (`- ↦ +` or operand swap) or using a
    sequential-remainder loop that gives `[1, ..., 1]` on `usd 10` with weights `[1, ..., 1, 91]`
    still preserves total and length, and is ruled out by `allocate_quota` and
    `total_take_allocate`.
