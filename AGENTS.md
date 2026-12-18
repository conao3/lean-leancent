# Development

- `LeanCents/Basic.lean`: currencies, `Money`, same-currency arithmetic and formatting.
- `LeanCents/Rounding.lean`: `Money.divRound`, `Money.div?`, `Money.mulDiv`, and `Money.mulDiv?`
  with `halfEven` and `halfUp`.
- `LeanCents/Split.lean`: `Money.split` and `Money.split?` with the conservation proofs.
- `LeanCents/Allocate.lean`: `Money.allocate` and `Money.allocate?` by natural-number weights
  (stack-safe linear folds, quota and prefix-order proofs).
- `LeanCents/Percent.lean`: `Rate` (decimal literals such as `8.25`) and `Money.percent`.
- `LeanCents/Bindings.lean`: monomorphic `TaggedMoney` facade for `leanfran generate` (TypeScript,
  Python, Rust, Go); operations delegate to `Money c` except `total?`, which uses a proved
  single-pass streaming fold.
- `Tests/`: compile-time checks (`#guard`, `decide`, `fail_if_success`, `#guard_msgs`,
  `#print axioms`) and the runtime cases run by `lake test`.
- `audit/`: separate Lake package running leanassay mutation checks (`make audit`).
- `bindings/`: leanfran-generated TypeScript, Python, Rust, and Go bindings, examples, and shared
  parity tests (`bindings/parity-cases.json`), configured by `leanfran.toml`.

Use the Lean version pinned in `lean-toolchain` and keep the library free of external Lake
dependencies. Keep the helpers that accept a zero divisor (`splitNat`, `splitInt`,
`RoundingMode.roundNat`, `RoundingMode.roundInt`, `allocGo`, `allocNat`, `allocInt`) and their
lemmas `private`, so that callers only reach them through `Money.split`, `Money.divRound` and
`Money.allocate`, which demand positive divisors or weight sums.

## Verification

Run `nix develop -c make check` and `nix build` before committing.

- `make check`: `treefmt --ci`, `lake build --wfail`, leankeel, `lake test` and the shared Lean parity suite.
- leankeel checks the library, tests, and `ParityMain.lean` under the six deny rules in
  `leankeel.toml` (`hasSorry`, `customAxiom`, `nonStandardAxiom`, `unsafeDecl`, `externDecl`,
  `implementedBy`).
- `lake test` builds `Tests`, which fails the build when a case, a type-error check or an axiom
  check fails, then runs the runtime cases.
- `nix build` runs `lake build --wfail` and `lake test`; `nix run` runs the test driver.
- `nix flake check` checks formatting with nixfmt.
- `make test-parity-lean`: builds `leancents_parity` (`ParityMain.lean`) and evaluates all 56
  shared JSON cases in `bindings/parity-cases.json` directly against `LeanCents.Bindings`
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
  - `make check-generate`: runs `leanfran generate` and fails on either modified or untracked files
    under the generated directories. Do not hand-edit generated files.
  - `make test-consumers`: runs `scripts/test-consumers.sh` to build local packages and verify fresh
    external consumers for Lean (Lake path dependency), TypeScript (npm tarball + `tsc`), Python
    (wheel), Rust (Cargo path dependency), and Go (local module `replace`).
- GitHub Actions (`.github/workflows/ci.yml`) runs on `master` pushes and pull requests with two
  jobs: `check` (`nix develop --command make check` (including Lean parity),
  `nix build`) and `bindings` (`nix develop .#bindings --command make check-generate`,
  `make test-bindings`, `make test-consumers`), reusing the pinned actions in
  `.github/workflows/actions.lock`.

## Proof scope

Proved for every amount and every positive divisor:

- `Money.total_split`, `Money.length_split`, `Money.split?_spec`: a split keeps the total and has
  exactly `k` parts.
- `Money.split_neg`: splitting `-m` negates every part, zero included.
- `Money.divRound_neg`: both rounding modes are symmetric around zero.
- `Money.divRound_exact`: an exact multiple divides exactly in both modes.
- `Money.split?_zero`, `Money.div?_zero`: the checked versions reject `0`.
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

These properties are also tested in `Tests/Cases.lean` and `Tests/Static.lean`.

## Mutation audit

A separate Lake package in `audit/` runs [leanassay](https://github.com/conao3/lean-leanassay)
(pinned at `c389ff7ba9d3734f2771d0a64c3ec238ed9cb799` in `audit/lakefile.toml` and
`audit/lake-manifest.json`, keeping the core library free of external dependencies) via
`nix develop -c make audit` (`lake -d audit build --wfail`):

- `Money.divRound`, `Money.split`, `Money.allocate`, `Money.percent`, and `Money.mulDiv` carry
  their arithmetic/branching logic directly in their public bodies so `#assay` mutates the real
  implementations while all zero-divisor helpers (`roundNat`, `roundInt`, `splitNat`, `splitInt`,
  `allocGo`, `allocNat`, `allocInt`) remain `private`.
- All seven `#assay` commands live in a single module (`audit/Audit.lean`) with
  `set_option assay.failOnHole true` so derived `Repr`/`DecidableEq`/`Arbitrary`/`Shrinkable`
  instances are generated once without cross-file clashes.
- Results: 106 mutants total (99 killed, 0 holes, 0 untested, 0 timed out):
  - `Money.divRound`: 50 mutants (47 killed, 2 equivalent, 1 stillborn)
  - `Money.split`: 15 mutants (15 killed)
  - `Money.allocate`: 13 mutants (13 killed)
  - `Money.percent`: 8 mutants (4 killed, 0 equivalent, 4 stillborn)
  - `Money.mulDiv`: 2 mutants (2 killed)
  - `Bindings.add?`: 8 mutants (8 killed)
  - `Bindings.sub?`: 10 mutants (10 killed)
- The two tagged operations check that mismatched currencies fail and that
  successful results have the correct currency and amount. Other host wrappers
  are checked by the parity suite. The generator and language runtimes are
  outside the Lean proofs.
- Three proved theorems (`Money.split_nonneg`, `Money.length_allocate`, `Money.allocate_nonneg`)
  are omitted from the `using` lists because they hold structurally for every generated body edit
  and would trigger leanassay's zero-kill warning under `--wfail`.
