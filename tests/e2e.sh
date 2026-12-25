#!/bin/sh
# Runs the built binary against examples/shell-suite and checks standard output and exit codes.
# Usage: sh tests/e2e.sh path/to/ci-flake-bisect
set -u
bin=$1
suite=examples/shell-suite
failures=0

expect() {
  label=$1 want_code=$2 want=$3
  shift 3
  got=$("$bin" --quiet "$@" 2>/dev/null)
  code=$?
  if [ "$code" -eq "$want_code" ] && [ "$got" = "$want" ]; then
    echo "ok    $label"
  else
    printf 'FAIL  %s\n  want (%s): %s\n  got  (%s): %s\n' "$label" "$want_code" "$want" "$code" "$got"
    failures=$((failures + 1))
  fi
}

expect "hunts down the hidden flake" 1 \
"ORDER-DEPENDENT  test_default_config (shuffle 1, seed 1)
  polluter       test_load_plugins
  victim         test_default_config" \
  --tests $suite/tests.txt -- $suite/run.sh

expect "is green when nothing is shuffled" 0 \
"NO FLAKE FOUND   declared order and 0 shuffles (seed 1)" \
  --tests $suite/tests.txt --shuffles 0 -- $suite/run.sh

expect "says so when the given order does not break the victim" 0 \
"PASSES           test_default_config passes alone and in the given order" \
  --tests $suite/tests.txt --victim test_default_config -- $suite/run.sh

expect "rejects a victim that is not listed" 2 \
"UNKNOWN TEST     nope is not in the test list" \
  --tests $suite/tests.txt --victim nope -- $suite/run.sh

expect "refuses a runner that never names a failure" 2 "" \
  --tests $suite/tests.txt -- false

expect "needs a command" 2 "" --tests $suite/tests.txt

exit "$((failures > 0))"
