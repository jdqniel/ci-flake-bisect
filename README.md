# ci-flake-bisect

[![ci](https://github.com/jdqniel/ci-flake-bisect/actions/workflows/ci.yml/badge.svg)](https://github.com/jdqniel/ci-flake-bisect/actions/workflows/ci.yml)

Some tests fail only because another test ran first. `ci-flake-bisect` finds them by shuffling your
suite, then shrinks the failing order to the tests that matter: the polluters and their victim.

It is written in [Blood](https://github.com/anomalyco/blood), and the search is built on Blood's
effect system.

```console
$ cd examples/shell-suite
$ ./run.sh $(grep -v '#' tests.txt); echo $?
0
$ ci-flake-bisect --tests tests.txt -- ./run.sh
  ran 8, 0 failed (23 ms)
shuffle 1/50
  ran 8, 1 failed (36 ms)
  ran 1, 0 failed (10 ms)
  ran 1, 0 failed (9 ms)
suspect test_default_config: passes alone, fails after 2 tests
  ran 3, 1 failed (16 ms)
  ran 2, 1 failed (9 ms)
shrunk 2 -> 1
  ran 2, 1 failed (8 ms)
  ran 1, 0 failed (9 ms)
ORDER-DEPENDENT  test_default_config (shuffle 1, seed 1)
  polluter       test_load_plugins
  victim         test_default_config
```

The suite is green in its declared order. `test_load_plugins` leaves a variable behind that
`test_default_config` assumes is unset, and nobody notices until the order changes.

## Usage

```
ci-flake-bisect --tests FILE [--shuffles N] [--seed N] [--victim TEST]
                [--fail-prefix TEXT] [--timeout SECONDS] [--quiet] -- COMMAND...
```

`FILE` has one test name per line. The names are appended to `COMMAND`, which must:

1. run them in the order given, in one process, starting from a clean state;
2. print a line with `--fail-prefix` (default `FAILED `) and the test's name for each failure.

pytest does both with `-rf`:

```console
$ cd examples/pytest-suite
$ ci-flake-bisect --quiet --tests tests.txt -- pytest -q -rf
ORDER-DEPENDENT  test_shop.py::test_total_is_plain (the given order)
  polluter       test_shop.py::test_register_currency
  polluter       test_shop.py::test_register_discount
  victim         test_shop.py::test_total_is_plain
```

Turn off plugins that reorder or parallelize tests, such as `pytest-randomly` and `pytest-xdist`.

If you already have the order that failed in CI, put it in `FILE` and name the test with `--victim`
to skip the shuffling.

| Result | Meaning | Exit code |
|---|---|---|
| `NO FLAKE FOUND` | Nothing failed in the declared order or any shuffle | 0 |
| `PASSES` | The `--victim` does not fail in the given order | 0 |
| `ORDER-DEPENDENT` | Passes alone, fails after the polluters listed | 1 |
| `FAILS ALONE` | Fails with nothing before it, so order is not the cause | 1 |
| `UNSTABLE` | Gave different answers for the same order | 1 |
| `UNKNOWN TEST`, or an error | Bad input, or the command failed without naming a test | 2 |

## Why effects

A bisection tool spends its life running slow, stateful processes, which makes the tool itself hard
to test. Here the search only says what it needs:

```blood
pub service TestRunner {
    fn run(order: Vec<str>) -> Report fails { RunnerError };
}

pub fn diagnose(order: Vec<str>, victim: str) -> Verdict
    needs { TestRunner, Journal } fails { RunnerError }
```

`diagnose` has no `needs` entry for processes, files or clocks, so the compiler rejects any attempt
to use one. The caller decides what `TestRunner` means:

```blood
// The command line: real processes, a seeded shuffle.
provide { TestRunner.Process(command, "FAILED ", 0), Rng.Seeded(1) } { search(tests, .None, 50)? }

// A test: rules in memory, and a count of the runs.
provide { TestRunner.Simulated(rules), Journal.Null } {
    assert diagnose(order, "t90")? == Verdict.OrderDependent { victim: "t90", polluters: ["t17"] }
    assert Ledger.runs() < 25
}
```

Handlers also stack. `TestRunner.Timed` and `TestRunner.Cached` each wrap whichever runner is already
installed. The engine turns the cache on around delta debugging only, then checks the answer with it
off, so a cached result can't hide an unstable test.

Blood's effects are narrower than those of Koka or OCaml: an operation returns to its caller exactly
once, and a handler can't capture or replay the continuation. This tool doesn't need that.

`make example` runs the whole search over a 200-test suite with a two-polluter bug, using 80
simulated runs and no processes.

## How it works

1. **Hunt.** Run the declared order, then seeded shuffles. When a test fails, run it alone. If it
   fails alone, set it aside; otherwise it is a victim.
2. **Shrink.** Apply [`ddmin`](https://www.st.cs.uni-saarland.de/papers/tse2002/) to the tests that
   ran before the victim. The result is 1-minimal: remove any one polluter and the victim passes.
3. **Confirm.** Run the minimal sequence and the victim alone once more, uncached.

```
main.blood ── wires real layers ──┐
                                  ▼
report.blood ─► engine.blood ─► ddmin.blood        no host access
                     │ needs
                     ▼
        TestRunner · Rng · Journal                 effects.blood
                     ▲ answered by
Process · Simulated · Cached · Timed · Seeded · Stderr · Null
```

## Limits

- 1-minimal is not the smallest possible. If two different tests can each break the victim, you get
  one of them; fix it and run again.
- A test that passes only when another runs first shows up as `FAILS ALONE`.
- Test names go on the command line, so a very large suite can exceed the system's argument limit.
- Finding nothing in N shuffles is not proof. Raise `--shuffles` or change `--seed`.

## Build and test

You need Clang 16+ and Blood 0.0.19 (see its [releases](https://github.com/anomalyco/blood/releases)).

```sh
make build   # build/ci-flake-bisect
make check   # typecheck, lint, tests, end-to-end run, example
```

The suite covers the engine with in-memory handlers, checks `ddmin` against seeded random predicates
(1-minimality and exact recovery of planted culprits), and runs the built binary against a real shell
suite. Contributor notes are in [AGENTS.md](AGENTS.md).

## License

[MIT](LICENSE)
