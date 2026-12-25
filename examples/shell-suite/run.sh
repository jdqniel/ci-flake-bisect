#!/bin/sh
# A tiny test runner with a real order dependency. It runs the named tests in order, in one
# process, and prints "FAILED <name>" for each failure.
#
# test_load_plugins leaves PLUGIN_DIR behind, and test_default_config assumes it is unset.
unset PLUGIN_DIR
status=0

test_parse_args()      { [ "$(printf '%s' '-v')" = '-v' ]; }
test_load_plugins()    { PLUGIN_DIR=/opt/plugins; [ -n "$PLUGIN_DIR" ]; }
test_render_table()    { [ "$(printf '%3d' 7)" = '  7' ]; }
test_date_format()     { [ "$(printf '%04d' 42)" = '0042' ]; }
test_default_config()  { [ -z "${PLUGIN_DIR:-}" ]; }
test_retry_backoff()   { [ $((2 * 2 * 2)) -eq 8 ]; }
test_unicode_paths()   { [ "$(basename 'a/ñ')" = 'ñ' ]; }
test_exit_code()       { ! false; }

for name in "$@"; do
  if ! "$name"; then
    echo "FAILED $name"
    status=1
  fi
done
exit $status
