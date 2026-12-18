# Run inside the dev shell: `nix develop -c make check`.

LEAN_SOURCES := LeanCents.lean LeanCents Tests.lean Tests TestMain.lean

.PHONY: build test format format-check keel check audit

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
