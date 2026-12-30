.PHONY: test
test: unit-test integration-test

.PHONY: unit-test
unit-test:
	@blood test

.PHONY: integration-test
integration-test: build
	@./test/bats/bin/bats $(if $(shell command -v parallel),--jobs 8) test

.PHONY: check
check:
	@blood check
	@blood lint

.PHONY: build
build:
	@mkdir -p dist
	@blood build gob.cli.main -o dist/gob

# Searches for input that breaks a parser, for FUZZ_TIME per target.
FUZZ_TIME ?= 60s
.PHONY: fuzz
fuzz:
	@blood test -k "fuzz:" --fuzz $(FUZZ_TIME)

.PHONY: bench
bench:
	@blood bench gob
