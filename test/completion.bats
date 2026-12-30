#!/usr/bin/env bats

load 'test_helper'

@test "completion offers commands, flags and job IDs" {
  "$JOB_CLI" add sleep 300
  local job_id=$(get_job_field id)

  run "$JOB_CLI" __complete st
  assert_line --partial $'start\t'
  assert_line --partial $'stop\t'
  run "$JOB_CLI" __complete stop --
  assert_line --partial $'--force\t'
  run "$JOB_CLI" __complete stop ""
  assert_line "$job_id"$'\tsleep 300'
  assert_line ":4"
  run "$JOB_CLI" __complete run ma
  assert_output ":0"
}

@test "the bash completion script works in bash" {
  "$JOB_CLI" completion bash >gob.bash
  source gob.bash
  COMP_WORDS=("$JOB_CLI" run) COMP_CWORD=1
  _gob
  assert_equal "${COMPREPLY[*]}" "run runs"
}

@test "every shell has a script" {
  for shell in bash zsh fish powershell; do
    run "$JOB_CLI" completion "$shell"
    assert_success
    assert_output --partial "__complete"
  done
}
