#!/usr/bin/env bash
# Checks that check-metadata.sh rejects each kind of drift and that the Lean executables reject
# bad arguments. Run `make test-tools`, which builds the executables first.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/leancent-tools-XXXXXX")"
trap 'rm -rf "$work"' EXIT

fail() {
  echo "test-tools: $*" >&2
  exit 1
}

# expect STATUS TEXT COMMAND...: the command exits with STATUS and prints TEXT.
expect() {
  local want="$1" text="$2" out status=0
  shift 2
  out="$("$@" 2>&1)" || status=$?
  [[ $status == "$want" ]] || fail "'$*' exited with $status, expected $want: $out"
  [[ $out == *"$text"* ]] || fail "'$*' did not print '$text': $out"
}

expect_stdout() {
  local text="$1"
  shift
  "$@" >"$work/stdout" || fail "'$*' exited with $?"
  printf '%s\n' "$text" | diff -u - "$work/stdout" || fail "unexpected stdout from '$*'"
}

files=(
  README.md LICENSE lakefile.toml lean-toolchain audit/lean-toolchain site/package.json
  scripts/check-metadata.sh
  bindings/{typescript,python,rust,go}/{README.md,LICENSE}
  bindings/typescript/{package.json,package-lock.json} bindings/python/{pyproject.toml,uv.lock}
  bindings/rust/{Cargo.toml,Cargo.lock} bindings/go/go.mod
)
mkdir "$work/repo"
tar -cf - "${files[@]}" | tar -xf - -C "$work/repo"
check="$work/repo/scripts/check-metadata.sh"
expect 0 "" bash "$check"

# drift FILE SED_SCRIPT TEXT: the edit makes check-metadata.sh fail with TEXT.
drift() {
  local file="$work/repo/$1"
  cp "$file" "$work/original"
  sed -i -E "$2" "$file"
  ! cmp -s "$file" "$work/original" || fail "the edit '$2' does not change $1"
  expect 1 "$3" bash "$check"
  cp "$work/original" "$file"
}

drift audit/lean-toolchain 's/v[0-9.]+/v0.0.1/' "toolchain mismatch"
drift README.md 's/Lean-v[0-9.]+-blue/Lean-v0.0.1-blue/' "README.md mentions Lean v0.0.1"
drift bindings/typescript/package.json 's/("version": ")[0-9.]+/\10.0.1/' "version mismatch"
drift bindings/typescript/package-lock.json '1,5s/("version": ")[0-9.]+/\10.0.1/' "version mismatch"
drift bindings/python/uv.lock '/^name = "leancent"$/{n;s/"[0-9.]+"/"0.0.1"/}' "version mismatch"
drift bindings/rust/Cargo.lock '/^name = "leancent"$/{n;s/"[0-9.]+"/"0.0.1"/}' "version mismatch"
drift bindings/python/pyproject.toml 's/leanfran==[0-9.]+/leanfran==0.0.1/' "leanfran version mismatch"
drift bindings/rust/Cargo.toml 's/^(leanfran = ")[0-9.]+/\10.0.1/' "leanfran version mismatch"
drift bindings/go/go.mod 's/(leanfran-go v)[0-9.]+/\10.0.1/' "leanfran version mismatch"
drift site/package.json 's/("leanfran": ")[0-9.]+/\10.0.1/' "leanfran version mismatch"
drift bindings/go/LICENSE '1d' "differs from root LICENSE"
expect 0 "" bash "$check"

cli=.lake/build/bin/leancent
expect_stdout "1 1 0" "$cli" split USD 2 3
expect_stdout "0 -1 0" "$cli" allocate JPY -1 1 5 2
expect_stdout $'bank USD -0.10\nfee USD 0.10' "$cli" ledger USD bank -10 fee 4 fee 6
expect 1 "Expected" "$cli" split USD 1 0
expect 1 "Expected" "$cli" allocate USD 1 0 0
expect 1 "Expected" "$cli" allocate USD 1 -1 2
expect 1 "Expected" "$cli" ledger USD bank -10 fee 9
expect 1 "Expected" "$cli" ledger USD bank -10 fee
expect 1 "Expected" "$cli" ledger JPY bank -10 fee USD 10
expect 1 "Expected" "$cli" ledger EUR bank -10 fee 10

diffgen=.lake/build/bin/leancent_diffgen
expect 2 "missing value for --seed" "$diffgen" --seed
expect 2 "missing value for --per-op" "$diffgen" --seed 1 --per-op
expect 2 "invalid --seed value: x" "$diffgen" --seed x "$work/cases.json"
expect 2 "--per-op must be positive" "$diffgen" --per-op 0 "$work/cases.json"
expect 2 "unknown option: --bogus" "$diffgen" --bogus
expect 2 "invalid LEANCENT_DIFF_SEED: x" env LEANCENT_DIFF_SEED=x "$diffgen" "$work/cases.json"
expect 0 "seed 7" "$diffgen" --seed 7 --per-op 1 "$work/cases.json"

parity=.lake/build/bin/leancent_parity
expect 2 "usage: leancent_parity" "$parity" bindings/parity-cases.json extra
expect 1 "FAIL: " "$parity" "$work/missing.json"
echo '{}' > "$work/empty.json"
expect 1 "fixture categories mismatch" "$parity" "$work/empty.json"

echo "check-metadata.sh, leancent_diffgen and leancent_parity reject every bad input"
