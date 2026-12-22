#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || ! $1 =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
  echo "usage: $0 <major.minor.patch>" >&2
  exit 2
fi

cd "$(dirname "$0")/.."
version=$1
sed -i "s/^version = .*/version = \"$version\"/" lakefile.toml bindings/rust/Cargo.toml
sed -i -E \
  -e "s/^rev = \"v[0-9]+\.[0-9]+\.[0-9]+\"/rev = \"v$version\"/" \
  -e "s|(github\.com/conao3/lean-leancent/bindings/go@v)[0-9]+\.[0-9]+\.[0-9]+|\1$version|g" \
  README.md
grep -Fq "rev = \"v$version\"" README.md || {
  echo "bump-version.sh: failed to update Lean rev in README.md" >&2
  exit 1
}
grep -Fq "github.com/conao3/lean-leancent/bindings/go@v$version" README.md || {
  echo "bump-version.sh: failed to update Go module tag in README.md" >&2
  exit 1
}
npm --prefix bindings/typescript version --offline --no-git-tag-version --ignore-scripts "$version"
uv --directory bindings/python version "$version" --no-sync
cargo update --manifest-path bindings/rust/Cargo.toml --workspace
