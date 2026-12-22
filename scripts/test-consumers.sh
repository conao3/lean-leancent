#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/leancent-consumers-XXXXXX")"
cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

extract_quickstart_block() {
  local lang="$1" out="$2"
  awk -v lang="$lang" '
    /^## Quick start$/ { in_qs = 1; next }
    in_qs && /^## / { in_qs = 0 }
    in_qs && $0 == "```" lang { in_block = 1; found = 1; next }
    in_block && /^```$/ { in_block = 0; exit }
    in_block { print }
    END { if (!found) exit 1 }
  ' "$REPO_ROOT/README.md" > "$out" || {
    echo "test-consumers: failed to extract Quick start '$lang' block from README.md" >&2
    exit 1
  }
  [[ -s "$out" ]] || {
    echo "test-consumers: Quick start '$lang' block in README.md is empty" >&2
    exit 1
  }
}

assert_contains() {
  local label="$1" needle="$2" haystack="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "test-consumers: $label output missing '$needle': $haystack" >&2
    exit 1
  fi
}

echo "=== [1/5] Lean (Lake consumer + README Quick start) ==="
LEAN_DIR="$WORK_DIR/lean-consumer"
mkdir -p "$LEAN_DIR"
cp "$REPO_ROOT/lean-toolchain" "$LEAN_DIR/lean-toolchain"
cat > "$LEAN_DIR/lakefile.toml" <<EOF
name = "consumer"
defaultTargets = ["consumer", "readme_quickstart"]

[[require]]
name = "leancent"
path = "$REPO_ROOT"

[[lean_exe]]
name = "consumer"
root = "Main"

[[lean_exe]]
name = "readme_quickstart"
root = "ReadmeQuickstart"
EOF
extract_quickstart_block lean "$LEAN_DIR/ReadmeQuickstart.lean"
cat > "$LEAN_DIR/Main.lean" <<'EOF'
import Leancent

open Leancent

def main : IO Unit := do
  let shares := (usd 10).allocate [1, 1, 1, 1, 1, 1, 1, 1, 1, 91] (by decide)
  assert! (shares.map (·.amount) == [1, 0, 0, 0, 0, 0, 0, 0, 0, 9])
  let taxEven := (usd 200).percent 8.25 .halfEven
  let taxUp := (usd 200).percent 8.25 .halfUp
  assert! (taxEven.amount == 16 && taxUp.amount == 17)
  let big : Int := 100000000000000000000000000
  let bigShares := (usd big).allocate [1, 2] (by decide)
  assert! (bigShares.map (·.amount) == [33333333333333333333333334, 66666666666666666666666666])
  assert! ((usd 100).allocate? [] == none)
  assert! ((usd 100).allocate? [0, 0] == none)
  assert! ((usd 100).split? 0 == none)
  assert! ((usd 100).div? 0 .halfEven == none)
  assert! ((usd 10000).mulDiv 17 31 .halfEven == usd 5484)
  assert! ((usd 10000).mulDiv? 17 0 .halfEven == none)
  IO.println s!"PASS Lean Lake consumer: {shares.map Money.format}"
EOF
(cd "$LEAN_DIR" && lake build --wfail && lake exe consumer)
lean_qs_out="$(cd "$LEAN_DIR" && lake exe readme_quickstart)"
assert_contains "README Lean Quick start" "USD 33.34, USD 33.33, USD 33.33" "$lean_qs_out"
assert_contains "README Lean Quick start" "USD 0.09" "$lean_qs_out"

echo "=== [2/5] TypeScript (local npm tarball + tsc + node + README Quick start) ==="
TS_PACK="$WORK_DIR/ts-pack"
TS_DIR="$WORK_DIR/ts-consumer"
mkdir -p "$TS_PACK" "$TS_DIR"
# Build fresh declarations and JS. Never pack stale files left in dist/.
TS_BUILD="$WORK_DIR/ts-build"
mkdir -p "$TS_BUILD"
(cd "$REPO_ROOT/bindings/typescript" && npm run build -- --outDir "$TS_BUILD/dist")
cp "$REPO_ROOT/bindings/typescript/"{package.json,README.md,LICENSE} "$TS_BUILD/"
(cd "$TS_BUILD" && npm pack --quiet --pack-destination "$TS_PACK")
TGZ="$(ls "$TS_PACK"/leancent-*.tgz)"
extract_quickstart_block ts "$TS_DIR/readme_quickstart.ts"
cat > "$TS_DIR/package.json" <<'EOF'
{
  "name": "ts-consumer",
  "private": true,
  "type": "module"
}
EOF
cat > "$TS_DIR/tsconfig.json" <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "skipLibCheck": false
  },
  "include": ["consumer.ts", "readme_quickstart.ts"]
}
EOF
cat > "$TS_DIR/consumer.ts" <<'EOF'
import {
  Currency,
  add,
  allocate,
  div,
  format,
  jpy,
  mkRate,
  mulDiv,
  percent,
  split,
  usd,
} from "leancent"

function check(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(msg)
}

const shares = allocate(usd(10n), [1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 1n, 91n])
check(shares !== null, "shares should not be null")
check(
  shares.map((p) => p.amount).join(",") === "1,0,0,0,0,0,0,0,0,9",
  "unexpected allocation",
)

const rate = mkRate(825n, 2n)
check(format(percent(usd(200n), rate, "halfEven")) === "USD 0.16", "halfEven")
check(format(percent(usd(200n), rate, "halfUp")) === "USD 0.17", "halfUp")

const bigShares = allocate(usd(100000000000000000000000000n), [1n, 2n])
check(bigShares !== null, "bigShares should not be null")
check(
  bigShares.map((p) => p.amount).join(",") ===
    "33333333333333333333333334,66666666666666666666666666",
  "unexpected bigint allocation",
)

check(add(usd(100n), jpy(100n)) === null, "mixed currency should return null")
check(allocate(usd(100n), []) === null, "empty weights should return null")
check(allocate(usd(100n), [0n, 0n]) === null, "all-zero weights should return null")
check(split(usd(100n), 0n) === null, "zero split should return null")
check(div(usd(100n), 0n, "halfEven") === null, "zero div should return null")
const prorated = mulDiv(usd(10000n), 17n, 31n, "halfEven")
check(prorated !== null && prorated.currency === "USD" && prorated.amount === 5484n, "mulDiv proration")
check(mulDiv(usd(10000n), 17n, 0n, "halfEven") === null, "zero mulDiv should return null")
check("issues" in Currency["~standard"].validate("EUR"), "unknown currency rejected")
console.log("PASS TypeScript consumer:", shares.map(format))
EOF
(cd "$TS_DIR" && npm install --no-audit --no-fund "$TGZ" && tsc --noEmit && node consumer.ts)
ts_qs_out="$(cd "$TS_DIR" && node readme_quickstart.ts)"
ts_ex_out="$(cd "$REPO_ROOT/bindings/typescript" && node examples/basic.ts)"
assert_contains "README TypeScript Quick start" "USD 33.34" "$ts_qs_out"
assert_contains "README TypeScript Quick start" "USD 0.16" "$ts_qs_out"
assert_contains "TypeScript examples/basic.ts" "USD 33.34" "$ts_ex_out"

echo "=== [3/5] Python (local wheel consumer + README Quick start) ==="
PY_DIST="$WORK_DIR/py-dist"
PY_DIR="$WORK_DIR/py-consumer"
mkdir -p "$PY_DIST" "$PY_DIR"
PY_BUILD="$WORK_DIR/py-build"
mkdir -p "$PY_BUILD"
cp -R "$REPO_ROOT/bindings/python/"{pyproject.toml,src,README.md,LICENSE} "$PY_BUILD/"
(cd "$PY_BUILD" && uv build --wheel --out-dir "$PY_DIST")
WHEEL="$(ls "$PY_DIST"/leancent-*.whl)"
extract_quickstart_block python "$PY_DIR/readme_quickstart.py"
cat > "$PY_DIR/consumer.py" <<'EOF'
from pydantic import ValidationError
import leancent

shares = leancent.allocate(leancent.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
assert shares is not None
assert [p.amount for p in shares] == [1, 0, 0, 0, 0, 0, 0, 0, 0, 9]

rate = leancent.mk_rate(825, 2)
assert leancent.format_money(leancent.percent(leancent.usd(200), rate, leancent.RoundingMode.halfEven)) == "USD 0.16"
assert leancent.format_money(leancent.percent(leancent.usd(200), rate, leancent.RoundingMode.halfUp)) == "USD 0.17"

big_shares = leancent.allocate(leancent.usd(10**26), [1, 2])
assert big_shares is not None
assert [p.amount for p in big_shares] == [33333333333333333333333334, 66666666666666666666666666]

assert leancent.add(leancent.usd(100), leancent.jpy(100)) is None
assert leancent.allocate(leancent.usd(100), []) is None
assert leancent.allocate(leancent.usd(100), [0, 0]) is None
assert leancent.split(leancent.usd(100), 0) is None
assert leancent.div(leancent.usd(100), 0, leancent.RoundingMode.halfEven) is None
prorated = leancent.mul_div(leancent.usd(10000), 17, 31, leancent.RoundingMode.halfEven)
assert prorated is not None and prorated.currency == leancent.Currency.USD and prorated.amount == 5484
assert leancent.mul_div(leancent.usd(10000), 17, 0, leancent.RoundingMode.halfEven) is None

try:
    leancent.mk_rate(-1, 2)
    raise AssertionError("expected ValidationError for negative Nat")
except (ValidationError, ValueError, TypeError):
    pass

print("PASS Python wheel consumer:", [leancent.format_money(p) for p in shares])
EOF
(cd "$PY_DIR" && uv venv .venv && uv pip install --python .venv/bin/python "$WHEEL" && .venv/bin/python consumer.py)
py_qs_out="$(cd "$PY_DIR" && .venv/bin/python readme_quickstart.py)"
py_ex_out="$(cd "$PY_DIR" && .venv/bin/python "$REPO_ROOT/bindings/python/examples/basic.py")"
assert_contains "README Python Quick start" "USD 33.34" "$py_qs_out"
assert_contains "README Python Quick start" "USD 0.16" "$py_qs_out"
assert_contains "Python examples/basic.py" "USD 33.34" "$py_ex_out"

echo "=== [4/5] Rust (Cargo path dependency consumer + README Quick start) ==="
RS_DIR="$WORK_DIR/rust-consumer"
mkdir -p "$RS_DIR/src/bin"
cat > "$RS_DIR/Cargo.toml" <<EOF
[package]
name = "rust-consumer"
version = "0.1.0"
edition = "2021"
default-run = "rust-consumer"

[dependencies]
leancent = { path = "$REPO_ROOT/bindings/rust" }
EOF
extract_quickstart_block rust "$RS_DIR/src/bin/readme_quickstart.rs"
cat > "$RS_DIR/src/main.rs" <<'EOF'
use leancent::{add, allocate, div, format, jpy, mk_rate, mul_div, percent, split, usd, Currency, Int, Nat, RoundingMode};

fn main() {
    let weights: Vec<Nat> = [1_u64, 1, 1, 1, 1, 1, 1, 1, 1, 91].into_iter().map(Nat::from).collect();
    let shares = allocate(usd(Int::from(10)), weights).expect("valid allocation");
    let amounts: Vec<String> = shares.iter().map(|p| p.amount.to_string()).collect();
    assert_eq!(amounts, vec!["1", "0", "0", "0", "0", "0", "0", "0", "0", "9"]);

    let rate = mk_rate(Nat::from(825_u64), Nat::from(2_u64));
    assert_eq!(format(percent(usd(Int::from(200)), rate.clone(), RoundingMode::HalfEven)), "USD 0.16");
    assert_eq!(format(percent(usd(Int::from(200)), rate, RoundingMode::HalfUp)), "USD 0.17");

    let big: Int = "100000000000000000000000000".parse().expect("bigint");
    let big_shares = allocate(usd(big), vec![Nat::from(1_u64), Nat::from(2_u64)]).expect("big alloc");
    assert_eq!(
        big_shares.iter().map(|p| p.amount.to_string()).collect::<Vec<_>>(),
        vec!["33333333333333333333333334", "66666666666666666666666666"]
    );

    assert!(add(usd(Int::from(100)), jpy(Int::from(100))).is_none());
    assert!(allocate(usd(Int::from(100)), vec![]).is_none());
    assert!(allocate(usd(Int::from(100)), vec![Nat::from(0_u64), Nat::from(0_u64)]).is_none());
    assert!(split(usd(Int::from(100)), Nat::from(0_u64)).is_none());
    assert!(div(usd(Int::from(100)), Nat::from(0_u64), RoundingMode::HalfEven).is_none());
    let prorated = mul_div(
        usd(Int::from(10000)),
        Nat::from(17_u64),
        Nat::from(31_u64),
        RoundingMode::HalfEven,
    )
    .expect("mul_div proration");
    assert_eq!(prorated.currency, Currency::USD);
    assert_eq!(prorated.amount.to_string(), "5484");
    assert!(mul_div(
        usd(Int::from(10000)),
        Nat::from(17_u64),
        Nat::from(0_u64),
        RoundingMode::HalfEven,
    )
    .is_none());

    let formatted: Vec<String> = shares.into_iter().map(format).collect();
    println!("PASS Rust Cargo path consumer: {formatted:?}");
}
EOF
(cd "$RS_DIR" && cargo run --bin rust-consumer)
rs_qs_out="$(cd "$RS_DIR" && cargo run --quiet --bin readme_quickstart)"
assert_contains "README Rust Quick start" "USD 33.34" "$rs_qs_out"
assert_contains "README Rust Quick start" "USD 0.16" "$rs_qs_out"

echo "=== [5/5] Go (local module replace consumer + README Quick start) ==="
GO_DIR="$WORK_DIR/go-consumer"
mkdir -p "$GO_DIR/cmd/readme"
cat > "$GO_DIR/go.mod" <<EOF
module example.com/leancent-consumer

go 1.26

require github.com/conao3/lean-leancent/bindings/go v0.0.0

replace github.com/conao3/lean-leancent/bindings/go => $REPO_ROOT/bindings/go
EOF
extract_quickstart_block go "$GO_DIR/cmd/readme/main.go"
cat > "$GO_DIR/main.go" <<'EOF'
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
	ws := make([]*big.Int, len(raw))
	for i, w := range raw {
		ws[i] = big.NewInt(w)
	}
	shares, err := leancent.Allocate(ten, ws)
	if err != nil || shares == nil || len(*shares) != 10 {
		panic("allocation failed")
	}
	if (*shares)[0].Amount.String() != "1" || (*shares)[9].Amount.String() != "9" {
		panic("unexpected allocation shares")
	}

	two, _ := leancent.Usd(big.NewInt(200))
	rate, _ := leancent.MkRate(big.NewInt(825), big.NewInt(2))
	tEven, _ := leancent.Percent(two, rate, leancent.HalfEven())
	tUp, _ := leancent.Percent(two, rate, leancent.HalfUp())
	sEven, _ := leancent.Format(tEven)
	sUp, _ := leancent.Format(tUp)
	if sEven != "USD 0.16" || sUp != "USD 0.17" {
		panic("unexpected percent result")
	}

	bigAmt, _ := new(big.Int).SetString("100000000000000000000000000", 10)
	bigM, _ := leancent.Usd(bigAmt)
	bigShares, err := leancent.Allocate(bigM, []*big.Int{big.NewInt(1), big.NewInt(2)})
	if err != nil || bigShares == nil ||
		(*bigShares)[0].Amount.String() != "33333333333333333333333334" ||
		(*bigShares)[1].Amount.String() != "66666666666666666666666666" {
		panic("bigint allocation failed")
	}

	u100, _ := leancent.Usd(big.NewInt(100))
	j100, _ := leancent.Jpy(big.NewInt(100))
	if mixed, err := leancent.Add(u100, j100); err != nil || mixed != nil {
		panic("mixed currency should return nil")
	}
	if empty, err := leancent.Allocate(u100, []*big.Int{}); err != nil || empty != nil {
		panic("empty weights should return nil")
	}
	if zeros, err := leancent.Allocate(u100, []*big.Int{big.NewInt(0), big.NewInt(0)}); err != nil || zeros != nil {
		panic("all-zero weights should return nil")
	}
	if sp, err := leancent.Split(u100, big.NewInt(0)); err != nil || sp != nil {
		panic("zero split should return nil")
	}
	if dv, err := leancent.Div(u100, big.NewInt(0), leancent.HalfEven()); err != nil || dv != nil {
		panic("zero div should return nil")
	}
	u10000, _ := leancent.Usd(big.NewInt(10000))
	prorated, err := leancent.MulDiv(u10000, big.NewInt(17), big.NewInt(31), leancent.HalfEven())
	if err != nil || prorated == nil || prorated.Currency != leancent.USD() || prorated.Amount.String() != "5484" {
		panic("mulDiv proration failed")
	}
	if md0, err := leancent.MulDiv(u10000, big.NewInt(17), big.NewInt(0), leancent.HalfEven()); err != nil || md0 != nil {
		panic("zero mulDiv should return nil")
	}
	if _, err := leancent.MkRate(big.NewInt(-1), big.NewInt(2)); err == nil {
		panic("negative Nat should error")
	}

	formatted := make([]string, len(*shares))
	for i, p := range *shares {
		formatted[i], _ = leancent.Format(p)
	}
	fmt.Printf("PASS Go local-replace consumer: %v\n", formatted)
}
EOF
(cd "$GO_DIR" && go mod tidy && go run .)
go_qs_out="$(cd "$GO_DIR" && go run ./cmd/readme)"
go_ex_out="$(cd "$REPO_ROOT/bindings/go" && go run -mod=readonly ./examples/basic)"
assert_contains "README Go Quick start" "USD 33.34" "$go_qs_out"
assert_contains "Go examples/basic" "USD 33.34" "$go_ex_out"

# Preserve only the exact packages exercised above, after all consumers pass.
if [[ -n "${LEANCENT_DIST:-}" ]]; then
  rm -rf "$LEANCENT_DIST"
  mkdir -p "$LEANCENT_DIST"
  cp "$TGZ" "$WHEEL" "$LEANCENT_DIST/"
  (cd "$LEANCENT_DIST" && sha256sum "$(basename "$TGZ")" "$(basename "$WHEEL")" > SHA256SUMS)
fi
echo "=== ALL 5 FRESH DOWNSTREAM CONSUMERS + README QUICKSTART EXAMPLES PASSED ==="
