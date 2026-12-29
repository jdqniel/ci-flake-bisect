# ci-flake-bisect

[![ci](https://github.com/jdqniel/ci-flake-bisect/actions/workflows/ci.yml/badge.svg)](https://github.com/jdqniel/ci-flake-bisect/actions/workflows/ci.yml)

Order-dependent flaky test detector and `ddmin` minimizer written in [Blood](https://github.com/anomalyco/blood). Shuffles your suite to expose hidden state pollution, then shrinks the failing sequence to the exact polluter(s) and victim.

```console
$ cd examples/shell-suite
$ ci-flake-bisect --tests tests.txt -- ./run.sh
  ran 8, 0 failed (23 ms)
shuffle 1/50
  ran 8, 1 failed (36 ms)
suspect test_default_config: passes alone, fails after 2 tests
shrunk 2 -> 1
ORDER-DEPENDENT  test_default_config (shuffle 1, seed 1)
  polluter       test_load_plugins
  victim         test_default_config
```

## Usage

```sh
ci-flake-bisect --tests FILE [--shuffles N] [--seed N] [--victim TEST] \
                [--fail-prefix TEXT] [--timeout SECONDS] [--quiet] -- COMMAND...
```

`FILE` lists one test name per line. `COMMAND` receives them in order, runs them in one process, and prints `<--fail-prefix><test>` on failure (default `FAILED `). Pass `--victim` to bisect an already-known failing order without shuffling.

With `pytest` (disable `pytest-randomly` / `pytest-xdist`):

```console
$ cd examples/pytest-suite
$ ci-flake-bisect --quiet --tests tests.txt -- pytest -q -rf
ORDER-DEPENDENT  test_shop.py::test_total_is_plain (the given order)
  polluter       test_shop.py::test_register_currency
  polluter       test_shop.py::test_register_discount
  victim         test_shop.py::test_total_is_plain
```

| Result | Meaning | Exit |
| --- | --- | --- |
| `NO FLAKE FOUND` / `PASSES` | No order-dependent failure found | 0 |
| `ORDER-DEPENDENT` | Passes alone; fails after the listed polluters | 1 |
| `FAILS ALONE` / `UNSTABLE` | Fails in isolation or non-deterministic on re-run | 1 |
| `UNKNOWN TEST` / error | Invalid input or runner crashed without naming a test | 2 |

## Why Blood effects

The search engine declares only the three effects it needs—the compiler rejects any direct process, file, or clock call inside it:

```blood
pub service TestRunner {
    fn run(order: Vec<str>) -> Report fails { RunnerError };
}

pub fn diagnose(order: Vec<str>, victim: str) -> Verdict
    needs { TestRunner, Journal } fails { RunnerError }
```

The CLI installs `TestRunner.Process` + `Rng.Seeded`; tests install `TestRunner.Simulated` in memory. Wrappers (`TestRunner.Cached`, `TestRunner.Timed`) stack cleanly—caching is enabled during `ddmin` and disabled for final confirmation so cached results never mask an `UNSTABLE` test.

*(Note: Blood 0.0.26 effects are single-shot without `resume`, which is all this architecture needs.)*

```text
main.blood ── wires handlers ──▶ report ─▶ engine ─▶ ddmin   (pure; no host access)
                                              │ needs
                                   TestRunner · Rng · Journal
                                              ▲ provided by
                      Process · Simulated · Cached · Timed · Seeded · Stderr · Null
```

## Build & test

Requires Clang 16+ and Blood 0.0.26 ([releases](https://github.com/anomalyco/blood/releases)).

```sh
make build     # build/ci-flake-bisect
make check     # typecheck, lint, 26 Blood tests, 6 E2E checks, 200-test in-memory demo
make example   # run the 200-test simulated two-polluter demo
```

Notes & Blood 0.0.26 quirks: [AGENTS.md](AGENTS.md). License: [MIT](LICENSE).
