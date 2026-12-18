# Run inside the dev shell: `nix develop -c make check`.

LEAN_SOURCES := LeanCents.lean LeanCents Tests.lean Tests TestMain.lean ParityMain.lean
GENERATED_DIRS := \
	bindings/typescript/src/generated \
	bindings/python/src/leancents/generated \
	bindings/rust/src/generated \
	bindings/go/generated

.PHONY: build test test-parity-lean format format-check keel check audit generate check-generate bootstrap-bindings test-bindings test-consumers

build:
	lake build --wfail LeanCents Tests leancents_test

test: build
	lake test

test-parity-lean: build
	lake build --wfail leancents_parity
	lake exe leancents_parity bindings/parity-cases.json

format:
	treefmt

format-check:
	treefmt --ci

keel: build
	leankeel --output text source check-source --config leankeel.toml --paths $(LEAN_SOURCES)

check: format-check build keel test test-parity-lean

audit:
	lake -d audit build --wfail

generate:
	leanfran generate

check-generate: generate
	git diff --exit-code -- $(GENERATED_DIRS)
	@untracked="$$(git ls-files --others --exclude-standard -- $(GENERATED_DIRS))"; \
	if [ -n "$$untracked" ]; then \
		printf 'Untracked generated files:\n%s\n' "$$untracked" >&2; \
		exit 1; \
	fi

bootstrap-bindings:
	cd bindings/typescript && npm ci
	cd bindings/python && uv sync --frozen --no-install-project

test-bindings: bootstrap-bindings
	cd bindings/typescript && npm run typecheck && npm test && npm run example
	cd bindings/python && PYTHONPATH=src .venv/bin/python -m unittest discover -s tests -v && PYTHONPATH=src .venv/bin/python examples/basic.py
	cd bindings/rust && cargo test --locked && cargo run --locked --example basic
	cd bindings/go && go test -mod=readonly -v ./... && go run -mod=readonly ./examples/basic

test-consumers: bootstrap-bindings
	LEANCENTS_DIST=build/packages bash scripts/test-consumers.sh
