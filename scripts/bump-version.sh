#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || ! $1 =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
  echo "usage: $0 <major.minor.patch>" >&2
  exit 2
fi

cd "$(dirname "$0")/.."
version=$1
sed -i "s/^version = .*/version = \"$version\"/" lakefile.toml bindings/rust/Cargo.toml
npm --prefix bindings/typescript version --offline --no-git-tag-version --ignore-scripts "$version"
uv --directory bindings/python version "$version" --no-sync
cargo update --manifest-path bindings/rust/Cargo.toml --workspace
