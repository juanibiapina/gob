#!/usr/bin/env bats

load 'test_helper'

@test "after a crash the next daemon ends what the last one left running" {
  "$JOB_CLI" add -- sh -c 'sleep 300 & wait'
  local job_id=$(get_job_field id)
  local pid=$(get_job_field pid)

  kill -9 "$(cat "$(get_runtime_dir)/daemon.pid")"

  run "$JOB_CLI" runs "$job_id"
  assert_success
  assert_output --partial "(unknown)"
  run kill -0 "$pid"
  assert_failure
  run kill -0 -- "-$pid"
  assert_failure
}

@test "stop --force ends a job that ignores SIGTERM, also while a stop is under way" {
  "$JOB_CLI" add -- sh -c 'trap "" TERM; echo ready; while :; do sleep 0.05; done'
  local job_id=$(get_job_field id)
  local pid=$(get_job_field pid)
  wait_for_log_content "$XDG_STATE_HOME/gob/logs/${job_id}-1.stdout.log" "ready"

  "$JOB_CLI" stop "$job_id" 3>&- &
  local stop_pid=$!
  wait_for_job_state "$job_id" "stopping"
  run kill -0 "$pid"
  assert_success

  run "$JOB_CLI" stop --force "$job_id"
  assert_success
  run kill -0 "$pid"
  assert_failure
  wait "$stop_pid"
}

@test "a child forked while handling SIGTERM does not outlive the job" {
  "$JOB_CLI" add -- sh -c 'trap "sleep 300 & echo \$! >child; exit 0" TERM; echo ready; while :; do sleep 0.05; done'
  local job_id=$(get_job_field id)
  wait_for_log_content "$XDG_STATE_HOME/gob/logs/${job_id}-1.stdout.log" "ready"

  run "$JOB_CLI" stop "$job_id"
  assert_success
  run kill -0 "$(cat child)"
  assert_failure
}

@test "programs are looked up in the PATH of whoever adds the job" {
  "$JOB_CLI" ping
  mkdir tools
  printf '#!/bin/sh\necho found me\n' >tools/only-here
  chmod +x tools/only-here

  PATH="$PWD/tools:$PATH" run "$JOB_CLI" run only-here
  assert_success
  run "$JOB_CLI" stdout "$(get_job_field id)"
  assert_output "found me"
}

@test "a program named by a relative path runs from the working directory" {
  printf '#!/bin/sh\npwd -P\n' >here.sh
  chmod +x here.sh
  run "$JOB_CLI" run ./here.sh
  assert_success
  run "$JOB_CLI" stdout "$(get_job_field id)"
  assert_output "$(pwd -P)"
}

@test "followed logs include a last line without a line end" {
  "$JOB_CLI" add -- sh -c 'sleep 0.2; printf unfinished'
  run "$JOB_CLI" await "$(get_job_field id)"
  assert_success
  assert_output --partial "] unfinished"
}
