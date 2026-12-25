BLOOD ?= blood
BIN := build/ci-flake-bisect

.PHONY: build typecheck lint test e2e example check clean

build:
	@mkdir -p build
	$(BLOOD) build flake.main --release -o $(BIN)

typecheck:
	$(BLOOD) check

lint: typecheck
	$(BLOOD) lint

test: typecheck
	$(BLOOD) test

# The built binary against a real shell test suite.
e2e: build
	sh tests/e2e.sh $(BIN)

example:
	$(BLOOD) run simulated.main

# One at a time: a second blood command in the same checkout supersedes the first and fails it.
check:
	$(MAKE) lint
	$(MAKE) test
	$(MAKE) e2e
	$(MAKE) example

clean:
	rm -rf build
