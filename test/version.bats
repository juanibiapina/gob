#!/usr/bin/env bats

load 'test_helper'

# A daemon of another version, as far as clients can tell
start_foreign_daemon() {
  mkdir -p "$(get_runtime_dir)"
  python3 "$BATS_TEST_DIRNAME/fixtures/foreign_daemon.py" "$(get_runtime_dir)/daemon.sock" "$1" 3>&- &
  foreign_pid=$!
  for _ in {1..100}; do [ -S "$(get_runtime_dir)/daemon.sock" ] && return; sleep 0.02; done
  return 1
}

stop_foreign_daemon() {
  kill "$foreign_pid" 2>/dev/null || true
  wait "$foreign_pid" 2>/dev/null || true
  rm -f "$(get_runtime_dir)/daemon.sock"
}

@test "commands refuse to talk to a daemon of another version" {
  start_foreign_daemon '{"success":true,"data":{"version":"0.0.1"}}'
  run "$JOB_CLI" list
  stop_foreign_daemon
  assert_failure
  assert_output --partial "version mismatch: daemon=0.0.1, client="
  assert_output --partial "gob shutdown"
}

@test "a daemon from before versions existed counts as another version" {
  start_foreign_daemon '{"success":false,"error":"unknown request type: version"}'
  run "$JOB_CLI" list
  stop_foreign_daemon
  assert_failure
  assert_output --partial "daemon=(pre-version-negotiation)"
}
