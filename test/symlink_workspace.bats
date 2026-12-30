#!/usr/bin/env bats

load 'test_helper'

@test "jobs started through a symlinked workspace are listed from the real path" {
  mkdir -p "$BATS_TEST_TMPDIR/real"
  ln -s "$BATS_TEST_TMPDIR/real" "$BATS_TEST_TMPDIR/link"

  cd "$BATS_TEST_TMPDIR/link"
  "$JOB_CLI" add sleep 300

  cd "$BATS_TEST_TMPDIR/real"
  run "$JOB_CLI" list
  assert_success
  assert_output --regexp "running: sleep 300"
}

@test "jobs started from the real path are listed through a symlinked workspace" {
  mkdir -p "$BATS_TEST_TMPDIR/real"
  ln -s "$BATS_TEST_TMPDIR/real" "$BATS_TEST_TMPDIR/link"

  cd "$BATS_TEST_TMPDIR/real"
  "$JOB_CLI" add sleep 300

  cd "$BATS_TEST_TMPDIR/link"
  run "$JOB_CLI" list
  assert_success
  assert_output --regexp "running: sleep 300"
}
