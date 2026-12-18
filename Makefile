# Run inside the dev shell: `nix develop -c make check`.

LEAN_SOURCES := LeanCents.lean LeanCents Tests.lean Tests TestMain.lean

.PHONY: build test format format-check keel check audit generate check-generate test-bindings

build:
	lake build --wfail LeanCents Tests leancents_test

test: build
	lake test

format:
	treefmt

format-check:
	treefmt --ci

keel:
	leankeel --output text source check-source --config leankeel.toml --paths $(LEAN_SOURCES)

check: format-check build keel test

audit:
	lake -d audit build --wfail

generate:
	leanfran generate

check-generate: generate
	git diff --exit-code \
		bindings/typescript/src/generated \
		bindings/python/src/leancents/generated \
		bindings/rust/src/generated \
		bindings/go/generated

test-bindings:
	cd bindings/typescript && npm test && npm run example
	cd bindings/python && PYTHONPATH=src .venv/bin/python -m unittest discover -s tests -v && PYTHONPATH=src .venv/bin/python examples/basic.py
	cd bindings/rust && cargo test && cargo run --example basic
	cd bindings/go && go test -v ./... && go run ./examples/basic
