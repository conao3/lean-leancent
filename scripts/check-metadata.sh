#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() {
  echo "check-metadata: $*" >&2
  exit 1
}

root_tc="$(tr -d '[:space:]' < lean-toolchain)"
audit_tc="$(tr -d '[:space:]' < audit/lean-toolchain)"
if [[ "$root_tc" != "$audit_tc" ]]; then
  fail "toolchain mismatch: lean-toolchain='$root_tc' vs audit/lean-toolchain='$audit_tc'"
fi

expected_lean_ver="${root_tc#leanprover/lean4:v}"
if [[ "$expected_lean_ver" == "$root_tc" || -z "$expected_lean_ver" ]]; then
  fail "unexpected lean-toolchain format: '$root_tc' (expected 'leanprover/lean4:v<version>')"
fi

actual_lean_out="$(lean --version)"
if [[ "$actual_lean_out" != *"version $expected_lean_ver"* ]]; then
  fail "active lean --version ('$actual_lean_out') does not match lean-toolchain ('v$expected_lean_ver')"
fi

readme_versions="$(grep -oE 'v4\.[0-9]+\.[0-9]+|Lean-v[0-9]+\.[0-9]+\.[0-9]+' README.md | sed 's/^Lean-//' | sort -u)"
[[ -n "$readme_versions" ]] || fail "README.md does not mention the Lean version"
while IFS= read -r version; do
  [[ "$version" == "v$expected_lean_ver" ]] || \
    fail "README.md mentions Lean $version, but lean-toolchain has v$expected_lean_ver"
done <<< "$readme_versions"

toml_field() {
  local file="$1" key="$2"
  sed -n -E "s/^${key}[[:space:]]*=[[:space:]]*\"([^\"]*)\"[[:space:]]*$/\1/p" "$file" | head -n 1
}

json_field() {
  local file="$1" key="$2"
  sed -n -E "s/^[[:space:]]*\"${key}\"[[:space:]]*:[[:space:]]*\"([^\"]*)\",?[[:space:]]*$/\1/p" "$file" | head -n 1
}

# Version of the leancent entry in a uv or Cargo lockfile.
lock_version() {
  sed -n -E '/^name = "leancent"$/{n;s/^version = "([^"]*)"$/\1/p;}' "$1"
}

lake_ver="$(toml_field lakefile.toml version)"
lake_desc="$(toml_field lakefile.toml description)"
lake_home="$(toml_field lakefile.toml homepage)"
lake_lic="$(toml_field lakefile.toml license)"

[[ -n "$lake_ver" && -n "$lake_desc" && -n "$lake_home" && -n "$lake_lic" ]] || \
  fail "missing required metadata field in lakefile.toml"

check_eq() {
  local field="$1" want="$2" got_file="$3" got="$4"
  if [[ "$got" != "$want" ]]; then
    fail "$field mismatch in $got_file: got '$got', expected '$want' (from lakefile.toml)"
  fi
}

check_eq version "$lake_ver" bindings/typescript/package.json "$(json_field bindings/typescript/package.json version)"
check_eq description "$lake_desc" bindings/typescript/package.json "$(json_field bindings/typescript/package.json description)"
check_eq homepage "$lake_home" bindings/typescript/package.json "$(json_field bindings/typescript/package.json homepage)"
check_eq license "$lake_lic" bindings/typescript/package.json "$(json_field bindings/typescript/package.json license)"

check_eq version "$lake_ver" bindings/python/pyproject.toml "$(toml_field bindings/python/pyproject.toml version)"
check_eq description "$lake_desc" bindings/python/pyproject.toml "$(toml_field bindings/python/pyproject.toml description)"
check_eq Homepage "$lake_home" bindings/python/pyproject.toml "$(toml_field bindings/python/pyproject.toml Homepage)"
check_eq license "$lake_lic" bindings/python/pyproject.toml "$(toml_field bindings/python/pyproject.toml license)"

check_eq version "$lake_ver" bindings/rust/Cargo.toml "$(toml_field bindings/rust/Cargo.toml version)"
check_eq description "$lake_desc" bindings/rust/Cargo.toml "$(toml_field bindings/rust/Cargo.toml description)"
check_eq homepage "$lake_home" bindings/rust/Cargo.toml "$(toml_field bindings/rust/Cargo.toml homepage)"
check_eq license "$lake_lic" bindings/rust/Cargo.toml "$(toml_field bindings/rust/Cargo.toml license)"

check_eq version "$lake_ver" bindings/typescript/package-lock.json "$(json_field bindings/typescript/package-lock.json version)"
check_eq version "$lake_ver" bindings/python/uv.lock "$(lock_version bindings/python/uv.lock)"
check_eq version "$lake_ver" bindings/rust/Cargo.lock "$(lock_version bindings/rust/Cargo.lock)"

# The generated code and every host runtime must use one leanfran release.
leanfran_ver="$(json_field bindings/typescript/package.json leanfran)"
[[ -n "$leanfran_ver" ]] || fail "missing leanfran version in bindings/typescript/package.json"
check_leanfran() {
  [[ "$2" == "$leanfran_ver" ]] || \
    fail "leanfran version mismatch in $1: got '$2', expected '$leanfran_ver' (from bindings/typescript/package.json)"
}
check_leanfran bindings/python/pyproject.toml "$(sed -n -E 's/.*"leanfran==([^"]*)".*/\1/p' bindings/python/pyproject.toml)"
check_leanfran bindings/rust/Cargo.toml "$(toml_field bindings/rust/Cargo.toml leanfran)"
check_leanfran bindings/go/go.mod "$(sed -n -E 's/^require github\.com\/conao3\/leanfran-go v(.*)$/\1/p' bindings/go/go.mod)"
check_leanfran site/package.json "$(json_field site/package.json leanfran)"

grep -Fq "rev = \"v$lake_ver\"" README.md || \
  fail "README.md is missing 'rev = \"v$lake_ver\"' matching lakefile.toml version"
grep -Fq "github.com/conao3/lean-leancent/bindings/go@v$lake_ver" README.md || \
  fail "README.md is missing 'bindings/go@v$lake_ver' matching lakefile.toml version"

for lang in typescript python rust go; do
  [[ -s "bindings/$lang/README.md" ]] || fail "missing or empty bindings/$lang/README.md"
  [[ -f "bindings/$lang/LICENSE" ]] || fail "missing bindings/$lang/LICENSE"
  cmp -s LICENSE "bindings/$lang/LICENSE" || fail "bindings/$lang/LICENSE differs from root LICENSE"
done
