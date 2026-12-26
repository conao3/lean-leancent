# Run inside the dev shell: `nix develop -c make check`.

LEAN_SOURCES := Main.lean Leancent.lean Leancent Tests.lean Tests TestMain.lean ParityMain.lean DiffMain.lean
DIFF_CASES := build/diff-cases.json
DIFF_SEED ?=
DIFF_PER_OP ?= 100
GENERATED_DIRS := \
	bindings/typescript/src/generated \
	bindings/python/src/leancent/generated \
	bindings/rust/src/generated \
	bindings/go/generated

.PHONY: build test test-parity-lean test-tools format format-check check-metadata keel check audit generate check-generate bootstrap-bindings test-bindings diff-cases test-diff test-consumers site-check site-browser-test

build:
	lake build --wfail Leancent leancent Tests leancent_test leancent_diffgen

test: build
	lake test

test-parity-lean: build
	lake build --wfail leancent_parity
	lake exe leancent_parity bindings/parity-cases.json

test-tools: test-parity-lean
	bash scripts/test-tools.sh

format:
	treefmt

format-check:
	treefmt --ci

check-metadata:
	bash scripts/check-metadata.sh

keel: build
	leankeel --output text source check-source --config leankeel.toml --paths $(LEAN_SOURCES)

check: format-check check-metadata build keel test test-parity-lean test-tools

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

diff-cases: build
	mkdir -p $(dir $(DIFF_CASES))
	lake exe leancent_diffgen $(if $(DIFF_SEED),--seed $(DIFF_SEED)) --per-op $(DIFF_PER_OP) $(DIFF_CASES)

test-diff: diff-cases bootstrap-bindings
	cd bindings/typescript && node test/diff.ts ../../$(DIFF_CASES)
	cd bindings/python && PYTHONPATH=src .venv/bin/python tests/diff_runner.py ../../$(DIFF_CASES)
	cd bindings/rust && cargo test --locked --test diff -- ../../$(DIFF_CASES)
	cd bindings/go && go run -mod=readonly ./internal/diff ../../$(DIFF_CASES)

test-consumers: bootstrap-bindings
	LEANCENT_DIST=build/packages bash scripts/test-consumers.sh

# The page in site/. It runs bindings/typescript/src, so check it after `make generate`.
site-check:
	cd site && pnpm install --frozen-lockfile && pnpm run check && pnpm run build

site-browser-test:
	node site/scripts/test-browser.mjs
