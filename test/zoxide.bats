#!/usr/bin/env bats
# ENHANCD_HISTORY_ZOXIDE_BACKEND: zoxide keeps the history.

load test_helper

@test "cd adds the new dir to zoxide and keeps no log" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b
  seed_zoxide "${HOME}/a"
  run_cd b
  assert_status 0
  assert_pwd "${HOME}/b"
  [[ $(zoxide_lines) == "$(printf '%s\n' "${HOME}/b" "${HOME}/a")" ]] ||
    _fail "unexpected zoxide db" "$(zoxide_lines)"
  [[ $(zoxide_adds) == "${HOME}/b" ]] || _fail "expected one zoxide add" "$(zoxide_adds)"
  [[ ! -e ${ENHANCD_DIR}/enhancd.log ]] || _fail "the log was created"
}

@test "an active zsh zoxide hook is not added twice by cd" {
  only_on zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b
  seed_zoxide "${HOME}/a"
  CD_CMD='__zoxide_hook() { command zoxide add -- "$PWD"; }; chpwd_functions=(__zoxide_hook); cd'
  run_cd b
  assert_status 0
  assert_pwd "${HOME}/b"
  [[ $(zoxide_adds) == "${HOME}/b" ]] || _fail "expected one zoxide add" "$(zoxide_adds)"
}

@test "an active bash zoxide hook keeps cd from adding" {
  only_on bash
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b
  seed_zoxide "${HOME}/a"
  # bash has no chpwd hook: zoxide adds the dir from PROMPT_COMMAND
  CD_CMD='__zoxide_hook() { command zoxide add -- "$PWD"; }; PROMPT_COMMAND="__zoxide_hook"; cd'
  run_cd b
  assert_status 0
  assert_pwd "${HOME}/b"
  [[ -z $(zoxide_adds) ]] || _fail "cd should leave adding to the hook" "$(zoxide_adds)"
}

@test "a failed cd is not added to zoxide" {
  only_on zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a old-dir/a
  seed_zoxide "${HOME}/a"
  START_DIR="${HOME}/old-dir/a"
  # zsh replaces a part of the current dir and the result does not exist
  run_cd old-dir missing-dir
  [[ ${status} -ne 0 ]] || _fail "cd should fail"
  [[ -z $(zoxide_adds) ]] || _fail "a failed cd was added" "$(zoxide_adds)"
  [[ $(zoxide_lines) == "${HOME}/a" ]] || _fail "a failed cd changed the db" "$(zoxide_lines)"
}

@test "cd with no argument offers HOME, then zoxide dirs in frecency order" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b c
  seed_zoxide "${HOME}" "${HOME}/c" "${HOME}/b" "${HOME}/a"
  run_cd
  assert_status 0
  assert_candidates "${HOME}" "${HOME}/c" "${HOME}/b" "${HOME}/a"
}

@test "the current dir is not offered by the zoxide backend" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b c
  seed_zoxide "${HOME}/c" "${HOME}/b" "${HOME}/a"
  START_DIR="${HOME}/b"
  run_cd
  assert_candidates "${HOME}" "${HOME}/c" "${HOME}/a"
}

@test "cd <name> offers zoxide dirs matching the name" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs src/enhancd work/enhancd other
  seed_zoxide "${HOME}/work/enhancd" "${HOME}/src/enhancd" "${HOME}/other"
  START_DIR="${HOME}/other"
  export ENHANCD_TEST_PICK=2
  run_cd enhancd
  assert_status 0
  assert_candidates "${HOME}/work/enhancd" "${HOME}/src/enhancd"
  assert_pwd "${HOME}/src/enhancd"
}

@test "cd - offers the MRU dirs from zoxide up to ENHANCD_HYPHEN_NUM" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a b c d
  seed_zoxide "${HOME}/d" "${HOME}/c" "${HOME}/b" "${HOME}/a"
  export ENHANCD_HYPHEN_NUM=2
  START_DIR="${HOME}/a"
  export ENHANCD_TEST_PICK=2
  run_cd -
  assert_status 0
  assert_candidates "${HOME}/d" "${HOME}/c"
  assert_pwd "${HOME}/c"
}

@test "ENHANCD_USE_ABBREV shows HOME as ~ with zoxide" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  export ENHANCD_USE_ABBREV=true
  make_dirs a b
  seed_zoxide "${HOME}/b" "${HOME}/a"
  export ENHANCD_TEST_PICK=2
  run_cd
  assert_status 0
  assert_candidates "~" "~/b" "~/a"
  assert_pwd "${HOME}/b"
}

@test "ENHANCD_USE_ABBREV goes to the zoxide dir also when there is one candidate" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  export ENHANCD_USE_ABBREV=true
  make_dirs a x/proj
  seed_zoxide "${HOME}/x/proj" "${HOME}/a"
  START_DIR="${HOME}/a"
  run_cd proj
  assert_status 0
  assert_pwd "${HOME}/x/proj"
}

@test "cd -- searches zoxide for a name starting with -" {
  only_on bash zsh
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  make_dirs a -dash
  seed_zoxide "${HOME}/-dash" "${HOME}/a"
  START_DIR="${HOME}/a"
  run_cd -- -dash
  assert_status 0
  assert_pwd "${HOME}/-dash"
}

@test "without zoxide the backend falls back to the log" {
  only_on bash zsh
  make_dirs a b
  seed_log "${HOME}/a" "${HOME}/b"
  rm -f "${TEST_PATH}/zoxide"
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=true
  export ENHANCD_TEST_PICK=2
  run_cd
  assert_status 0
  assert_candidates "${HOME}" "${HOME}/b" "${HOME}/a"
  assert_pwd "${HOME}/b"
}
