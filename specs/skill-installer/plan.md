# Skill installer: Plan

Spec: spec.md

## Approach
Write one Bash script, `scripts/install.sh`, that runs on Bash 3.2 (the macOS default) and on any later Bash. It is built from small functions:
- `parse_args`, `discover_skills`, `validate_skill`, `agent_dir`, `place_skill`, `remove_skill` and `print_summary`.
- `ask_*` functions that run only for values missing from the flags.

Agent paths live in a single `case` table. A plain Bash test script runs the installer against a temporary `HOME`, a temporary project and a fixture repo. CI runs shellcheck and the tests on Linux and macOS.

## Architecture impact
- New:
  - `scripts/install.sh`: the installer, with the subcommands `install` and `uninstall`.
  - `tests/install_test.sh`: the test runner and its assertions.
  - `tests/fixtures/skills/`: a valid skill, a skill with a name mismatch, a skill with a description that is too long, and a folder with no `SKILL.md`.
  - `.github/workflows/test.yml`: shellcheck and the tests on `ubuntu-latest` and `macos-latest`.
- Changed: `README.md` gets an Install section (FR-16).
- Data or model changes, and migration of existing data: none.
- Public API or contract changes:
  - New CLI: `scripts/install.sh [install|uninstall] [--agent <list>] [--scope user|project] [--project <path>] [--skill <list|all>] [--copy|--link] [--yes] [--dry-run] [--help]`.
  - Exit codes 0, 1 and 2 (D-15).
  - Agent names used in `--agent`: `claude`, `codex`, `cursor`, `antigravity`, `copilot` (C-2).

## Phases
### Phase 1: Non-interactive install
- Goal: a working install driven entirely by flags, with validation, summary and exit codes, plus tests and CI from the start.
- Covers: FR-1 (`install`, `--help` and usage errors), FR-2, FR-3 (`--skill` only), FR-4, FR-5 and FR-6 (flags only), FR-7, FR-8, FR-9 (`--yes`, and skipping without a TTY), FR-10 (`--yes`, and skipping without a TTY), FR-11 (flag parsing), FR-12, FR-15, FR-17, and the AC-12.2 skip rule (D-18).
- Not in this phase: interactive prompts, `--dry-run` and `uninstall`. Until Phase 2, a missing value exits 2 even with a TTY.
- Deliverable: `scripts/install.sh install --agent claude --scope user --skill all` installs us2spec. The tests and CI pass.
- Done when:
  - The AC-1.x, 2.x, 3.2, 3.3, 4.x, 6.1 (flag), 7.x, 8.x, 9.2, 10.2, 11.1, 12.x, 15.x and 17.1 tests pass on Linux and macOS in CI.
  - shellcheck is clean.
  - The agent paths have been checked against vendor docs, and any change has been recorded through amend mode.
- Depends on: none.

### Phase 2: Interactive mode and dry-run
- Goal: the original story's experience. The script asks for anything missing, and dry-run makes no changes.
- Covers:
  - FR-3 (the selection list, AC-3.1 interactively), FR-5 and FR-6 (prompts, AC-5.1, AC-6.1 re-ask), FR-9 (the overwrite/skip prompt, AC-9.1), FR-10 (the create prompt, AC-10.1).
  - FR-11 (flags and prompts mixed), FR-13.
- Not in this phase: `uninstall`.
- Deliverable: running `scripts/install.sh` with no flags in a terminal walks through skills → agents → scope → project → method.
- Done when: the AC-3.1, 5.1, 6.1 (interactive), 9.1, 10.1 and 13.1 tests pass, and a manual run in a real terminal works on Linux.
- Depends on: Phase 1.

### Phase 3: Uninstall
- Goal: safely remove skills that this repo installed.
- Covers: FR-14, and FR-1 (the `uninstall` subcommand).
- Not in this phase: removing skills that did not come from this repo.
- Deliverable: `scripts/install.sh uninstall` removes linked and copied installs, after confirmation.
- Done when: the AC-14.1 and AC-14.2 tests pass, together with the dry-run and no-TTY variants.
- Depends on: Phase 2 (it reuses the prompts and dry-run).

### Phase 4: Documentation
- Goal: users can install skills without reading the script.
- Covers: FR-16.
- Not in this phase: per-agent setup guides.
- Deliverable: an Install section in `README.md`.
- Done when: AC-16.1 holds, and every example command in the README has been run once.
- Depends on: Phase 3.

## Alternatives considered
- A third-party installer CLI (for example `npx skills add <repo>`): rejected. It adds a Node dependency and we would not control its agent paths or behaviour.
- A Python script: rejected. It needs Python on the machine, and Bash is enough.
- bats-core for tests: rejected. A plain Bash test script needs no dependency (decided during planning).
- A separate `uninstall.sh`: rejected by D-14.
- Bash 4+ features (associative arrays, `mapfile`): rejected because macOS ships Bash 3.2.

## Risks
- **Bash 3.2 and BSD tools on macOS.**
  - Mitigation: no `declare -A`, `mapfile`, `${x,,}`, `readlink -f`, `sed -i` or GNU-only flags. Resolve paths with `cd -P … && pwd -P`, copy with `cp -R`. The macOS CI job catches regressions.
- **Frontmatter parsing without a YAML library.**
  - Mitigation: an awk parser limited to top-level `key: value`, single- or double-quoted values, and block scalars (`>` and `|`). Anything else makes the skill invalid, with a clear reason. Fixtures cover each form.
- **Agent paths change over time, and Cursor's user path is unverified (spec D-20).**
  - Mitigation: one `case` table that records each vendor doc URL. The README notes the Cursor caveat.
- **Prompts cannot be tested without a TTY.**
  - Mitigation: prompts read from stdin. Interactive mode is on when `[ -t 0 ]`, or when the undocumented test variable `SKILL_INSTALLER_INTERACTIVE=1` is set, so tests can pipe answers (D-3).
- **Overwrite or uninstall deletes the wrong thing.**
  - Mitigation: delete only `<target>/<skill-name>`, never its parents. Refuse to delete when the path is empty or is `/`. Uninstall only removes skills from this repo (FR-14). Tests assert that unrelated folders survive.

## Test strategy
- Integration tests (`tests/install_test.sh`):
  - Each case copies `scripts/install.sh` and `tests/fixtures/skills/` into a temporary repo, and sets `HOME` to a temporary folder.
  - It runs the script, then asserts the exit code, the files and symlinks on disk, and the summary and stderr lines.
  - Each AC has at least one named case.
- Static analysis: `shellcheck scripts/install.sh tests/install_test.sh`.
- CI: both of the above on `ubuntu-latest` and `macos-latest`, on every push and pull request.
- Manual: one interactive run in a real terminal at the end of Phase 2.

## Decisions
- D-1: Test framework? → A plain Bash test script with no dependencies.
- D-2: CI? → GitHub Actions running shellcheck and the tests on Linux and macOS.
- D-3: How are prompts tested? → Prompts read stdin. `SKILL_INSTALLER_INTERACTIVE=1` forces interactive mode. It exists for tests and is not documented in `--help` or the README.
- D-4: Bash version? → 3.2 or later.
- D-5: Phase order? → Flags-only install, then interactive mode and dry-run, then uninstall, then docs.
- ~~D-6: Agent IDs for `--agent`? → `claude`, `codex`, `cursor`, `gemini` and `copilot`.~~ (replaced by D-7, C-2)
- D-7: Agent IDs for `--agent`? → `claude`, `codex`, `cursor`, `antigravity` and `copilot`.
