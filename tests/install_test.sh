#!/usr/bin/env bash
# Tests for scripts/install.sh. Each test_* function runs in its own subshell
# against a throwaway repo (script + fixture skills), HOME and project.
# Usage: bash tests/install_test.sh [name-filter]
set -u

ROOT=$(cd -P "$(dirname "$0")/.." && pwd -P)
FILTER=${1:-}

# ---------------------------------------------------------------- helpers
setup() {
  TMP=$(mktemp -d)
  TMP=$(cd -P "$TMP" && pwd -P)
  trap 'chmod -R u+w "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT
  REPO="$TMP/repo"
  mkdir -p "$REPO/scripts" "$TMP/home" "$TMP/proj" "$TMP/elsewhere"
  cp "$ROOT/scripts/install.sh" "$REPO/scripts/install.sh"
  cp -R "$ROOT/tests/fixtures/skills" "$REPO/skills"
  # Every agent looks installed unless a test removes its home folder.
  mkdir -p "$TMP/home/.claude" "$TMP/home/.codex" "$TMP/home/.cursor" "$TMP/home/.gemini" "$TMP/home/.copilot"
  H="$TMP/home"
  P="$TMP/proj"
  SKILLS="$REPO/skills"
  INPUT=""
  INTERACTIVE=""
  CWD="$TMP/elsewhere"
}

# run_installer <args...>: sets STATUS, OUT, ERR. Uses INPUT (piped) and INTERACTIVE.
run_installer() {
  local env_i=()
  [ -n "$INTERACTIVE" ] && env_i=(SKILL_INSTALLER_INTERACTIVE=1)
  if [ -n "$INPUT" ]; then
    (cd "$CWD" && printf '%b' "$INPUT" | env HOME="$H" ${env_i[@]+"${env_i[@]}"} "$BASH" "$REPO/scripts/install.sh" "$@" >"$TMP/out" 2>"$TMP/err")
  else
    (cd "$CWD" && env HOME="$H" ${env_i[@]+"${env_i[@]}"} "$BASH" "$REPO/scripts/install.sh" "$@" </dev/null >"$TMP/out" 2>"$TMP/err")
  fi
  STATUS=$?
  OUT=$(cat "$TMP/out")
  ERR=$(cat "$TMP/err")
}

indent() { while IFS= read -r l; do echo "      $l"; done; }

fail() {
  echo "    FAIL: $*"
  echo "    --- exit: ${STATUS:-?}"
  echo "    --- stdout:"; printf '%s\n' "${OUT:-}" | indent
  echo "    --- stderr:"; printf '%s\n' "${ERR:-}" | indent
  exit 1
}

assert_exit() { [ "$STATUS" = "$1" ] || fail "expected exit $1, got $STATUS"; }
assert_link() {
  [ -L "$1" ] || fail "$1 is not a symlink"
  [ "$(readlink "$1")" = "$2" ] || fail "$1 points to $(readlink "$1"), expected $2"
}
assert_copy() {
  [ -d "$1" ] && [ ! -L "$1" ] || fail "$1 is not a real directory"
  diff -r "$1" "$2" >/dev/null || fail "$1 differs from $2"
}
assert_absent() { [ ! -e "$1" ] && [ ! -L "$1" ] || fail "$1 should not exist"; }
assert_exists() { [ -e "$1" ] || [ -L "$1" ] || fail "$1 should exist"; }
assert_out() { case $OUT in *"$1"*) ;; *) fail "stdout does not contain '$1'" ;; esac; }
assert_err() { case $ERR in *"$1"*) ;; *) fail "stderr does not contain '$1'" ;; esac; }
assert_not_err() { case $ERR in *"$1"*) fail "stderr should not contain '$1'" ;; esac; }
count_out() { printf '%s\n' "$OUT" | grep -c -- "$1"; }
tree_state() { (cd "$TMP" && find home proj -print | LC_ALL=C sort); }

# ---------------------------------------------------------------- FR-1 CLI
test_ac_1_1_help() {
  run_installer --help
  assert_exit 0
  for w in install uninstall --agent --scope --project --skill --link --copy --yes --dry-run --help; do
    assert_out "$w"
  done
}

test_ac_1_2_default_subcommand_is_install() {
  run_installer --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_1_3_unknown_flag() {
  run_installer --bogus
  assert_exit 2
  assert_err "unknown argument '--bogus'"
  assert_err "--help"
}

test_ac_1_3_unknown_subcommand() {
  run_installer reinstall
  assert_exit 2
  assert_err "unknown argument 'reinstall'"
}

test_link_and_copy_together_is_usage_error() {
  run_installer --link --copy
  assert_exit 2
}

test_bad_scope_value() {
  run_installer --scope global
  assert_exit 2
  assert_err "--scope must be"
}

# ---------------------------------------------------------------- FR-2/3 skills
test_ac_2_1_folder_without_skill_md_not_offered() {
  INTERACTIVE=1 INPUT='\n'
  run_installer --agent claude --scope user
  assert_exit 0
  assert_out "nothing to do"
  assert_err "valid-skill"
  assert_not_err "no-skill-md"
  run_installer --agent claude --scope user --skill no-skill-md
  assert_exit 2
  assert_err "unknown skill 'no-skill-md'"
}

test_ac_2_2_runs_from_other_directory() {
  CWD=/
  run_installer --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_3_2_skill_flag_asks_nothing() {
  run_installer --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_not_err "Skills to"
}

test_ac_3_3_unknown_skill() {
  run_installer --agent claude --scope user --skill nope
  assert_exit 2
  assert_err "unknown skill 'nope'"
}

test_skill_all_selects_every_skill() {
  run_installer --agent claude --scope user --skill all
  assert_exit 1 # bad-name and long-desc are invalid
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_link "$H/.claude/skills/valid-block" "$SKILLS/valid-block"
  assert_out "bad-name"
  assert_out "long-desc"
}

# ---------------------------------------------------------------- FR-8 validation
test_ac_8_1_name_mismatch_invalid() {
  run_installer --agent claude --scope user --skill bad-name
  assert_exit 1
  assert_out "invalid"
  assert_out "does not match folder 'bad-name'"
  assert_absent "$H/.claude/skills/bad-name"
}

test_ac_8_2_unknown_field_warns_and_installs() {
  run_installer --agent claude --scope user --skill valid-block
  assert_exit 0
  assert_err "argument-hint"
  assert_not_err "metadata"
  assert_link "$H/.claude/skills/valid-block" "$SKILLS/valid-block"
}

test_ac_8_3_long_description_invalid() {
  run_installer --agent claude --scope user --skill long-desc
  assert_exit 1
  assert_out "description is 1025 characters"
  assert_absent "$H/.claude/skills/long-desc"
}

test_repo_us2spec_validates_with_only_argument_hint_warning() {
  rm -rf "$SKILLS"; mkdir -p "$SKILLS"
  cp -R "$ROOT/skills/us2spec" "$SKILLS/us2spec"
  run_installer --agent claude --scope user --skill us2spec
  assert_exit 0
  assert_err "fields outside the Agent Skills spec: argument-hint"
}

test_missing_frontmatter_invalid() {
  mkdir -p "$SKILLS/plain"; echo "# no frontmatter" >"$SKILLS/plain/SKILL.md"
  run_installer --agent claude --scope user --skill plain
  assert_exit 1
  assert_out "does not start with ---"
}

test_bad_name_chars_invalid() {
  mkdir -p "$SKILLS/Bad--Name"
  printf -- '---\nname: Bad--Name\ndescription: x\n---\n' >"$SKILLS/Bad--Name/SKILL.md"
  run_installer --agent claude --scope user --skill Bad--Name
  assert_exit 1
  assert_out "must be lowercase"
}

# ---------------------------------------------------------------- FR-4/5/6/7 placement
test_ac_4_1_cursor_and_antigravity_user() {
  run_installer --agent cursor,antigravity --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
  assert_link "$H/.gemini/config/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_4_2_copilot_project() {
  run_installer --agent copilot --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.github/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_4_3_unknown_agent() {
  run_installer --agent foo --scope user --skill valid-skill
  assert_exit 2
  assert_err "unknown agent 'foo'"
}

test_claude_and_codex_paths_both_scopes() {
  run_installer --agent claude,codex --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_link "$H/.agents/skills/valid-skill" "$SKILLS/valid-skill"
  run_installer --agent claude,codex --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_copy "$P/.agents/skills/valid-skill" "$SKILLS/valid-skill"
}

test_cursor_antigravity_copilot_paths_other_scope() {
  run_installer --agent cursor,antigravity --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
  assert_copy "$P/.agents/skills/valid-skill" "$SKILLS/valid-skill"
  run_installer --agent copilot --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.copilot/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_6_1_bad_project_flag() {
  run_installer --agent claude --scope project --project "$TMP/missing" --skill valid-skill
  assert_exit 2
  assert_err "not an existing directory"
}

test_ac_7_1_user_default_absolute_symlink() {
  run_installer --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_out "installed (link)"
}

test_ac_7_2_project_default_copy() {
  run_installer --agent claude --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_exists "$P/.claude/skills/valid-skill/notes.txt"
  assert_out "installed (copy)"
}

test_ac_7_3_link_at_project() {
  run_installer --agent claude --scope project --project "$P" --skill valid-skill --link
  assert_exit 0
  assert_link "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_copy_at_user() {
  run_installer --agent claude --scope user --skill valid-skill --copy
  assert_exit 0
  assert_copy "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_relative_project_path_resolved() {
  CWD="$TMP"
  run_installer --agent claude --scope project --project proj --skill valid-skill
  assert_exit 0
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_17_1_shared_target_written_once() {
  run_installer --agent codex,antigravity --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.agents/skills/valid-skill" "$SKILLS/valid-skill"
  [ "$(count_out "valid-skill")" = 1 ] || fail "expected one summary line"
  assert_out "codex,antigravity"
  assert_not_err "Overwrite"
}

# ---------------------------------------------------------------- FR-9/10/12 confirmations
test_ac_9_2_overwrite_with_yes() {
  mkdir -p "$H/.claude/skills/valid-skill" "$H/.claude/skills/sibling"
  touch "$H/.claude/skills/valid-skill/old" "$H/.claude/skills/sibling/keep"
  run_installer --agent claude --scope user --skill valid-skill --yes
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_out "overwritten (link)"
  assert_exists "$H/.claude/skills/sibling/keep"
}

test_overwrite_symlink_does_not_touch_its_target() {
  mkdir -p "$TMP/other/valid-skill" "$H/.claude/skills"
  touch "$TMP/other/valid-skill/precious"
  ln -s "$TMP/other/valid-skill" "$H/.claude/skills/valid-skill"
  run_installer --agent claude --scope user --skill valid-skill --yes --copy
  assert_exit 0
  assert_copy "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_exists "$TMP/other/valid-skill/precious"
}

test_ac_12_2_existing_without_tty_or_yes() {
  mkdir -p "$H/.claude/skills/valid-skill"
  touch "$H/.claude/skills/valid-skill/old"
  run_installer --agent claude --scope user --skill valid-skill
  assert_exit 1
  assert_out "skipped: needs --yes"
  assert_exists "$H/.claude/skills/valid-skill/old"
}

test_missing_agent_home_created_with_yes() {
  rm -rf "$H/.cursor"
  run_installer --agent cursor --scope user --skill valid-skill --yes
  assert_exit 0
  assert_err "may not be installed"
  assert_link "$H/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
}

test_missing_agent_home_skipped_without_yes() {
  rm -rf "$H/.cursor"
  run_installer --agent cursor --scope user --skill valid-skill
  assert_exit 1
  assert_out "skipped: needs --yes"
  assert_absent "$H/.cursor"
}

test_ac_10_2_project_creates_without_question() {
  run_installer --agent cursor --scope project --project "$P" --skill valid-skill
  assert_exit 0
  assert_copy "$P/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
  assert_not_err "may not be installed"
}

test_ac_12_1_missing_agent_without_tty() {
  run_installer --scope user --skill valid-skill
  assert_exit 2
  assert_err "missing --agent"
}

test_missing_project_without_tty() {
  run_installer --agent claude --scope project --skill valid-skill
  assert_exit 2
  assert_err "missing --project"
}

test_ac_11_1_all_flags_ask_nothing() {
  # stdin is closed (/dev/null): any prompt would fail with "no more input".
  INTERACTIVE=1
  run_installer --agent claude --scope project --project "$P" --skill valid-skill --copy
  assert_exit 0
  assert_not_err "no more input"
}

# ---------------------------------------------------------------- FR-15 summary
test_ac_15_1_one_line_per_target() {
  run_installer --agent claude,cursor --scope user --skill valid-skill
  assert_exit 0
  [ "$(count_out "valid-skill ")" = 2 ] || fail "expected 2 summary lines"
}

test_ac_15_2_invalid_exits_1_ok_exits_0() {
  run_installer --agent claude --scope user --skill valid-skill,bad-name
  assert_exit 1
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  run_installer --agent cursor --scope user --skill valid-skill
  assert_exit 0
}

test_empty_selection_nothing_to_do() {
  run_installer --agent claude --scope user --skill ""
  assert_exit 0
  assert_out "nothing to do"
}

test_no_valid_skills() {
  rm -rf "$SKILLS/valid-skill" "$SKILLS/valid-block"
  run_installer --agent claude --scope user --skill all
  assert_exit 1
  assert_err "no installable skills"
}

test_unwritable_target_reported_and_continues() {
  [ "$(id -u)" = 0 ] && return 0 # root ignores permissions
  mkdir -p "$H/.claude/skills"
  chmod 555 "$H/.claude/skills"
  run_installer --agent claude,cursor --scope user --skill valid-skill
  assert_exit 1
  assert_out "failed"
  assert_link "$H/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
}

# ---------------------------------------------------------------- prompts (Phase 2)
test_prompt_list_with_commas_spaces_and_all() {
  INTERACTIVE=1 INPUT='1,3\n1\nuser\nlink\n'
  run_installer
  assert_exit 1 # skill 1 = bad-name (invalid), 3 = valid-block
  assert_out "bad-name"
  assert_link "$H/.claude/skills/valid-block" "$SKILLS/valid-block"
  INPUT='3 4\n1\nuser\n\n'
  run_installer --yes
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_prompt_invalid_choice_reasks() {
  INTERACTIVE=1 INPUT='9\nx\n4\n1\nweird\nuser\n\n'
  run_installer
  assert_exit 0
  assert_err "Invalid choice '9'"
  assert_err "Invalid choice 'x'"
  assert_err "Invalid choice 'weird'"
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_prompt_eof_exits_2() {
  INTERACTIVE=1 INPUT='4\n'
  run_installer
  assert_exit 2
  assert_err "no more input"
}

test_prompt_yes_no() {
  mkdir -p "$H/.claude/skills/valid-skill"
  INTERACTIVE=1 INPUT='maybe\ny\n'
  run_installer --agent claude --scope user --skill valid-skill --link
  assert_exit 0
  assert_err "Answer y or n"
  assert_out "overwritten (link)"
}

test_ac_3_1_select_all() {
  rm -rf "$SKILLS/bad-name" "$SKILLS/long-desc"
  mkdir -p "$SKILLS/third"; printf -- '---\nname: third\ndescription: x\n---\n' >"$SKILLS/third/SKILL.md"
  INTERACTIVE=1 INPUT='a\n'
  run_installer --agent claude --scope user --link
  assert_exit 0
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  assert_link "$H/.claude/skills/valid-block" "$SKILLS/valid-block"
  assert_link "$H/.claude/skills/third" "$SKILLS/third"
}

test_agents_chosen_by_number() {
  INTERACTIVE=1 INPUT='3,5\n'
  run_installer --skill valid-skill --scope user --link
  assert_exit 0
  assert_link "$H/.cursor/skills/valid-skill" "$SKILLS/valid-skill"
  assert_link "$H/.copilot/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_5_1_empty_project_uses_cwd() {
  CWD="$P"
  INTERACTIVE=1 INPUT='project\n\n\n'
  run_installer --agent claude --skill valid-skill
  assert_exit 0
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_ac_6_1_bad_project_reasks() {
  INTERACTIVE=1 INPUT="$TMP/missing\n$P\n\n"
  run_installer --agent claude --scope project --skill valid-skill
  assert_exit 0
  assert_err "is not an existing directory"
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_method_prompt_default_follows_scope() {
  INTERACTIVE=1 INPUT='\n'
  run_installer --agent claude --scope user --skill valid-skill
  assert_err "(default link)"
  assert_link "$H/.claude/skills/valid-skill" "$SKILLS/valid-skill"
  INPUT='\n'
  run_installer --agent claude --scope project --project "$P" --skill valid-skill
  assert_err "(default copy)"
  assert_copy "$P/.claude/skills/valid-skill" "$SKILLS/valid-skill"
}

test_mixed_flags_ask_only_missing() {
  INTERACTIVE=1 INPUT='4\nuser\n\n'
  run_installer --agent claude
  assert_exit 0
  assert_not_err "Agents:"
  assert_err "Skills to install:"
}

test_ac_9_1_interactive_skip() {
  mkdir -p "$H/.claude/skills/valid-skill"; touch "$H/.claude/skills/valid-skill/old"
  INTERACTIVE=1 INPUT='n\n'
  run_installer --agent claude --scope user --skill valid-skill --link
  assert_exit 0
  assert_out "skipped"
  assert_exists "$H/.claude/skills/valid-skill/old"
}

test_ac_10_1_decline_missing_agent_home() {
  rm -rf "$H/.cursor"
  INTERACTIVE=1 INPUT='n\n'
  run_installer --agent cursor --scope user --skill valid-skill --link
  assert_exit 0
  assert_out "skipped: agent not installed"
  assert_absent "$H/.cursor"
}

# ---------------------------------------------------------------- FR-13 dry-run
test_ac_13_1_dry_run_changes_nothing() {
  local before
  before=$(tree_state)
  run_installer --agent claude,cursor --scope user --skill valid-skill --dry-run
  assert_exit 0
  assert_out "[dry-run] link $H/.claude/skills/valid-skill"
  assert_out "[dry-run] create $H/.cursor/skills"
  assert_out "dry run"
  [ "$(tree_state)" = "$before" ] || fail "file tree changed"
}

test_dry_run_overwrite_keeps_existing() {
  mkdir -p "$P/.claude/skills/valid-skill"; touch "$P/.claude/skills/valid-skill/old"
  local before
  before=$(tree_state)
  run_installer --agent claude --scope project --project "$P" --skill valid-skill --dry-run --yes
  assert_exit 0
  assert_out "[dry-run] remove $P/.claude/skills/valid-skill"
  assert_out "[dry-run] copy"
  [ "$(tree_state)" = "$before" ] || fail "file tree changed"
}

# ---------------------------------------------------------------- FR-14 uninstall
test_ac_14_1_uninstall_link_and_copy() {
  run_installer --agent claude --scope user --skill valid-skill
  run_installer --agent claude --scope project --project "$P" --skill valid-skill
  run_installer uninstall --agent claude --scope user --skill valid-skill --yes
  assert_exit 0
  assert_out "removed"
  assert_absent "$H/.claude/skills/valid-skill"
  assert_exists "$SKILLS/valid-skill/SKILL.md"
  run_installer uninstall --agent claude --scope project --project "$P" --skill valid-skill --yes
  assert_exit 0
  assert_absent "$P/.claude/skills/valid-skill"
  assert_exists "$P/.claude/skills"
}

test_ac_14_2_uninstall_skips_foreign() {
  mkdir -p "$TMP/other/valid-skill" "$H/.claude/skills" "$H/.cursor/skills/valid-block"
  ln -s "$TMP/other/valid-skill" "$H/.claude/skills/valid-skill"
  printf -- '---\nname: something-else\ndescription: x\n---\n' >"$H/.cursor/skills/valid-block/SKILL.md"
  run_installer uninstall --agent claude,cursor --scope user --skill valid-skill,valid-block --yes
  assert_exit 0
  [ "$(count_out "not from this repo")" = 2 ] || fail "expected 2 foreign skips"
  assert_exists "$H/.claude/skills/valid-skill"
  assert_exists "$H/.cursor/skills/valid-block/SKILL.md"
}

test_uninstall_interactive_no_keeps() {
  run_installer --agent claude --scope user --skill valid-skill
  INTERACTIVE=1 INPUT='n\n'
  run_installer uninstall --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_exists "$H/.claude/skills/valid-skill"
}

test_uninstall_without_tty_or_yes() {
  run_installer --agent claude --scope user --skill valid-skill
  run_installer uninstall --agent claude --scope user --skill valid-skill
  assert_exit 1
  assert_out "skipped: needs --yes"
  assert_exists "$H/.claude/skills/valid-skill"
}

test_uninstall_dry_run() {
  run_installer --agent claude --scope user --skill valid-skill
  run_installer uninstall --agent claude --scope user --skill valid-skill --yes --dry-run
  assert_exit 0
  assert_out "[dry-run] remove"
  assert_exists "$H/.claude/skills/valid-skill"
}

test_uninstall_not_installed() {
  run_installer uninstall --agent claude --scope user --skill valid-skill --yes
  assert_exit 0
  assert_out "skipped: not installed"
}

test_uninstall_asks_no_method() {
  run_installer --agent claude --scope user --skill valid-skill
  INTERACTIVE=1 INPUT='y\n'
  run_installer uninstall --agent claude --scope user --skill valid-skill
  assert_exit 0
  assert_not_err "Install method"
  assert_absent "$H/.claude/skills/valid-skill"
}

# ---------------------------------------------------------------- runner
pass=0; failed=0; failures=""
for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
  case $t in *"$FILTER"*) ;; *) continue ;; esac
  if (setup; "$t") >"${TMPDIR:-/tmp}/install_test.$$" 2>&1; then
    pass=$((pass + 1))
    echo "ok   $t"
  else
    failed=$((failed + 1))
    failures="$failures $t"
    echo "FAIL $t"
    cat "${TMPDIR:-/tmp}/install_test.$$"
  fi
done
rm -f "${TMPDIR:-/tmp}/install_test.$$"
echo
echo "$pass passed, $failed failed"
[ $failed = 0 ]
