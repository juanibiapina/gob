#!/usr/bin/env bats

load 'test_helper'

tui() { python3 "$BATS_TEST_DIRNAME/fixtures/tui.py" "$JOB_CLI" "$@"; }

write_gobfile() {
  mkdir -p .config
  cat > .config/gobfile.toml <<EOF
[[job]]
command = "sleep 300"
description = "Runs with the TUI"
autostart = true

[[job]]
command = "sleep 301"

[[job]]
command = "sleep 302"
blocked = true
EOF
}

@test "the TUI shows jobs, starts one and quits" {
  "$JOB_CLI" run echo hello
  run tui wait:"echo hello" key:n wait:"Start New Job" key:"echo typed" key:$'\r' wait:"Started" key:q
  assert_success
  run "$JOB_CLI" list
  assert_output --partial "stopped (0): echo typed"
}

@test "the TUI runs a gobfile's autostart jobs while it is open" {
  write_gobfile
  run tui wait:"sleep 301" key:q
  assert_success
  run "$JOB_CLI" list
  assert_output --regexp "stopped: sleep 300"
  assert_output --partial "[-] stopped: sleep 301"
  assert_output --partial "[-] stopped: sleep 302"
  assert_equal "$("$JOB_CLI" list --json | jq -r '.[] | select(.command[1] == "300") | .run_count')" "1"
}

@test "closing the terminal stops the autostart jobs too" {
  write_gobfile
  run tui wait:"sleep 301" hangup
  assert_success
  run "$JOB_CLI" list
  assert_output --regexp "stopped: sleep 300"
}

@test "the TUI needs a terminal" {
  run "$JOB_CLI" tui </dev/null
  assert_failure
  assert_output --partial "needs a terminal"
}
