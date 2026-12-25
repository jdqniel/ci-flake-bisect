# ci-flake-bisect

Finds tests that fail only because of what ran before them, and shrinks the order to a minimal
polluter/victim sequence. Written in Blood 0.0.19; needs Clang 16+.

## Commands

| Task | Command |
|---|---|
| Everything CI runs | `make check` |
| Types and ownership | `blood check` |
| All tests, or some by name | `blood test`, `blood test -k ddmin` |
| Lint | `blood lint` |
| Binary at `build/ci-flake-bisect` | `make build` |
| Binary against a real shell suite | `make e2e` |
| In-memory demo | `make example` |

If `blood` is not on `PATH`, pass it: `make check BLOOD=/path/to/blood`.
Run one `blood` command at a time per checkout. A second one fails the first with
`source was superseded by a newer owner`.

## Layout

| File | Holds |
|---|---|
| `src/effects.blood` | The services: `TestRunner`, `Rng`, `Journal` |
| `src/ddmin.blood` | Generic delta debugging, no services |
| `src/engine.blood` | `hunt`, `diagnose`, `shuffle` |
| `src/runners.blood` | `TestRunner` layers: `Process`, `Simulated`, `Cached`, `Timed` |
| `src/rng.blood`, `src/journal.blood` | The other layers |
| `src/report.blood` | `search`, `render`, exit codes |
| `src/main.blood` | Command line; the only place real layers are wired |
| `tests/` | Blood tests, plus `e2e.sh` for the binary |
| `examples/simulated/` | Its own package, a member of `workspace.blood` |

## Invariants

- `ddmin.blood`, `engine.blood` and `report.blood` never name a `std.sys` or `std.os` service. A new
  need goes in `effects.blood` as a service, with a layer for the real thing and one for tests.
- `TestRunner.run` starts from a clean state every time. The search is wrong without that.
- `diagnose` rechecks its answer outside `TestRunner.Cached`. Keep that recheck uncached, or an
  unstable test gets reported as order-dependent.
- `TestRunner.Process` fails with `RunnerError` when the command exits nonzero and names no test.
  Never read that as a pass or a failure.
- Exit codes: 0 nothing found, 1 problem found, 2 could not tell.

## Blood notes

`blood guide list` shows the offline topics; `blood show SYMBOL` prints any definition, `std` included.

- Effects are `service` (operations), `layer` (a handler) and `provide { Layer } { .. }` (installs
  it). Functions declare `needs { Service }` and `fails { Error }`. A layer operation returns to its
  caller once; there is no `resume`.
- A layer that needs its own service (`layer S.Wrap: S needs { S }`) wraps the one already provided.
- Layer state is a `let` step holding `Shared<Mutex<T>>`. A step is a single call, so put nested
  construction in a helper (see `rng_state`).
- Closures are passed inline. One may fail if its parameter type ends in `fails E`.
- `let` is mutable. Arguments are borrowed unless marked `mut` or `move` at the call as well.
- There are no imports; use full paths. `test` is a keyword. A literal `$` in a string is `$$`.
- A second `main` in the same package fails to build with `unsupported generics`, so each example
  that has an entry point is its own package.
