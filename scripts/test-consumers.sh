#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/leancents-consumers-XXXXXX")"
cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

echo "=== [1/5] Lean (Lake consumer) ==="
LEAN_DIR="$WORK_DIR/lean-consumer"
mkdir -p "$LEAN_DIR"
cp "$REPO_ROOT/lean-toolchain" "$LEAN_DIR/lean-toolchain"
cat > "$LEAN_DIR/lakefile.toml" <<EOF
name = "consumer"
defaultTargets = ["consumer"]

[[require]]
name = "leancents"
path = "$REPO_ROOT"

[[lean_exe]]
name = "consumer"
root = "Main"
EOF
cat > "$LEAN_DIR/Main.lean" <<'EOF'
import LeanCents

open LeanCents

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

echo "=== [2/5] TypeScript (local npm tarball + tsc + node) ==="
TS_PACK="$WORK_DIR/ts-pack"
TS_DIR="$WORK_DIR/ts-consumer"
mkdir -p "$TS_PACK" "$TS_DIR"
# Build fresh declarations and JS. Never pack stale files left in dist/.
TS_BUILD="$WORK_DIR/ts-build"
mkdir -p "$TS_BUILD"
(cd "$REPO_ROOT/bindings/typescript" && npm run build -- --outDir "$TS_BUILD/dist")
cp "$REPO_ROOT/bindings/typescript/package.json" "$REPO_ROOT/LICENSE" "$TS_BUILD/"
(cd "$TS_BUILD" && npm pack --quiet --pack-destination "$TS_PACK")
TGZ="$(ls "$TS_PACK"/leancents-*.tgz)"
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
  "include": ["consumer.ts"]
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
} from "leancents"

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

echo "=== [3/5] Python (local wheel consumer) ==="
PY_DIST="$WORK_DIR/py-dist"
PY_DIR="$WORK_DIR/py-consumer"
mkdir -p "$PY_DIST" "$PY_DIR"
PY_BUILD="$WORK_DIR/py-build"
mkdir -p "$PY_BUILD"
cp -R "$REPO_ROOT/bindings/python/"{pyproject.toml,src} "$REPO_ROOT/LICENSE" "$PY_BUILD/"
(cd "$PY_BUILD" && uv build --wheel --out-dir "$PY_DIST")
WHEEL="$(ls "$PY_DIST"/leancents-*.whl)"
cat > "$PY_DIR/consumer.py" <<'EOF'
from pydantic import ValidationError
import leancents

shares = leancents.allocate(leancents.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
assert shares is not None
assert [p.amount for p in shares] == [1, 0, 0, 0, 0, 0, 0, 0, 0, 9]

rate = leancents.mk_rate(825, 2)
assert leancents.format_money(leancents.percent(leancents.usd(200), rate, leancents.RoundingMode.halfEven)) == "USD 0.16"
assert leancents.format_money(leancents.percent(leancents.usd(200), rate, leancents.RoundingMode.halfUp)) == "USD 0.17"

big_shares = leancents.allocate(leancents.usd(10**26), [1, 2])
assert big_shares is not None
assert [p.amount for p in big_shares] == [33333333333333333333333334, 66666666666666666666666666]

assert leancents.add(leancents.usd(100), leancents.jpy(100)) is None
assert leancents.allocate(leancents.usd(100), []) is None
assert leancents.allocate(leancents.usd(100), [0, 0]) is None
assert leancents.split(leancents.usd(100), 0) is None
assert leancents.div(leancents.usd(100), 0, leancents.RoundingMode.halfEven) is None
prorated = leancents.mul_div(leancents.usd(10000), 17, 31, leancents.RoundingMode.halfEven)
assert prorated is not None and prorated.currency == leancents.Currency.USD and prorated.amount == 5484
assert leancents.mul_div(leancents.usd(10000), 17, 0, leancents.RoundingMode.halfEven) is None

try:
    leancents.mk_rate(-1, 2)
    raise AssertionError("expected ValidationError for negative Nat")
except (ValidationError, ValueError, TypeError):
    pass

print("PASS Python wheel consumer:", [leancents.format_money(p) for p in shares])
EOF
(cd "$PY_DIR" && uv venv .venv && uv pip install --python .venv/bin/python "$WHEEL" && .venv/bin/python consumer.py)

echo "=== [4/5] Rust (Cargo path dependency consumer) ==="
RS_DIR="$WORK_DIR/rust-consumer"
mkdir -p "$RS_DIR/src"
cat > "$RS_DIR/Cargo.toml" <<EOF
[package]
name = "rust-consumer"
version = "0.1.0"
edition = "2021"

[dependencies]
leancents = { path = "$REPO_ROOT/bindings/rust" }
EOF
cat > "$RS_DIR/src/main.rs" <<'EOF'
use leancents::{add, allocate, div, format, jpy, mk_rate, mul_div, percent, split, usd, Currency, Int, Nat, RoundingMode};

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
(cd "$RS_DIR" && cargo run)

echo "=== [5/5] Go (local module replace consumer) ==="
GO_DIR="$WORK_DIR/go-consumer"
mkdir -p "$GO_DIR"
cat > "$GO_DIR/go.mod" <<EOF
module example.com/leancents-consumer

go 1.26

require github.com/conao3/lean-leancents/bindings/go v0.0.0

replace github.com/conao3/lean-leancents/bindings/go => $REPO_ROOT/bindings/go
EOF
cat > "$GO_DIR/main.go" <<'EOF'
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
	ws := make([]*big.Int, len(raw))
	for i, w := range raw {
		ws[i] = big.NewInt(w)
	}
	shares, err := leancents.Allocate(ten, ws)
	if err != nil || shares == nil || len(*shares) != 10 {
		panic("allocation failed")
	}
	if (*shares)[0].Amount.String() != "1" || (*shares)[9].Amount.String() != "9" {
		panic("unexpected allocation shares")
	}

	two, _ := leancents.Usd(big.NewInt(200))
	rate, _ := leancents.MkRate(big.NewInt(825), big.NewInt(2))
	tEven, _ := leancents.Percent(two, rate, leancents.HalfEven())
	tUp, _ := leancents.Percent(two, rate, leancents.HalfUp())
	sEven, _ := leancents.Format(tEven)
	sUp, _ := leancents.Format(tUp)
	if sEven != "USD 0.16" || sUp != "USD 0.17" {
		panic("unexpected percent result")
	}

	bigAmt, _ := new(big.Int).SetString("100000000000000000000000000", 10)
	bigM, _ := leancents.Usd(bigAmt)
	bigShares, err := leancents.Allocate(bigM, []*big.Int{big.NewInt(1), big.NewInt(2)})
	if err != nil || bigShares == nil ||
		(*bigShares)[0].Amount.String() != "33333333333333333333333334" ||
		(*bigShares)[1].Amount.String() != "66666666666666666666666666" {
		panic("bigint allocation failed")
	}

	u100, _ := leancents.Usd(big.NewInt(100))
	j100, _ := leancents.Jpy(big.NewInt(100))
	if mixed, err := leancents.Add(u100, j100); err != nil || mixed != nil {
		panic("mixed currency should return nil")
	}
	if empty, err := leancents.Allocate(u100, []*big.Int{}); err != nil || empty != nil {
		panic("empty weights should return nil")
	}
	if zeros, err := leancents.Allocate(u100, []*big.Int{big.NewInt(0), big.NewInt(0)}); err != nil || zeros != nil {
		panic("all-zero weights should return nil")
	}
	if sp, err := leancents.Split(u100, big.NewInt(0)); err != nil || sp != nil {
		panic("zero split should return nil")
	}
	if dv, err := leancents.Div(u100, big.NewInt(0), leancents.HalfEven()); err != nil || dv != nil {
		panic("zero div should return nil")
	}
	u10000, _ := leancents.Usd(big.NewInt(10000))
	prorated, err := leancents.MulDiv(u10000, big.NewInt(17), big.NewInt(31), leancents.HalfEven())
	if err != nil || prorated == nil || prorated.Currency != leancents.USD() || prorated.Amount.String() != "5484" {
		panic("mulDiv proration failed")
	}
	if md0, err := leancents.MulDiv(u10000, big.NewInt(17), big.NewInt(0), leancents.HalfEven()); err != nil || md0 != nil {
		panic("zero mulDiv should return nil")
	}
	if _, err := leancents.MkRate(big.NewInt(-1), big.NewInt(2)); err == nil {
		panic("negative Nat should error")
	}

	formatted := make([]string, len(*shares))
	for i, p := range *shares {
		formatted[i], _ = leancents.Format(p)
	}
	fmt.Printf("PASS Go local-replace consumer: %v\n", formatted)
}
EOF
(cd "$GO_DIR" && go mod tidy && go run .)

# Preserve only the exact packages exercised above, after all consumers pass.
if [[ -n "${LEANCENTS_DIST:-}" ]]; then
  mkdir -p "$LEANCENTS_DIST"
  cp "$TGZ" "$WHEEL" "$LEANCENTS_DIST/"
  (cd "$LEANCENTS_DIST" && sha256sum "$(basename "$TGZ")" "$(basename "$WHEEL")" > SHA256SUMS)
fi
echo "=== ALL 5 FRESH DOWNSTREAM CONSUMERS PASSED ==="
