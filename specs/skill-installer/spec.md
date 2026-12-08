# Skill installer: Spec

## User story
add a scripts folder with a script to install the skill for the 5 main agents used. The script must to ask the user which agent the skill is installed to, and if it's is installed at user level, or for a specific project. Follow `https://agentskills.io/specification` specifications

## Context
- Existing related features:
  - Skill catalogue: every skill lives in `skills/<name>/SKILL.md` (`skills/us2spec/SKILL.md`). `README.md` lists the skills but gives no install instructions.
  - No installer or `scripts/` folder exists yet.
- Overlaps: none.
- Incongruities and how this spec resolves them:
  - The Agent Skills spec uses `scripts/` *inside a skill* for code the agent runs. This installer is a tool for humans, so it lives in `scripts/` at the repo root (D-1).
  - `skills/us2spec/SKILL.md` has the frontmatter field `argument-hint`, which the Agent Skills spec does not define. The installer warns about such fields but still installs the skill (D-8).
  - The Agent Skills spec does not say where each agent reads skills from. The paths in FR-4 were checked against vendor docs on 2026-12-08 (D-20, C-2).

## Functional requirements
- FR-1: The system must provide one entry point, `scripts/install.sh`, with two subcommands: `install` (the default) and `uninstall`.
- FR-2: The system must discover the installable skills: every direct subfolder of `skills/` in this repo that contains a `SKILL.md`. It must find `skills/` relative to the script's own location, not the current directory.
- FR-3: The system must let the user choose one, several or all of the discovered skills.
- FR-4: The system must let the user choose one or more of these 5 agents. Each agent is installed into its own native folder:

  | Agent | User level | Project level (under `<project>/`) | Agent home (FR-10) |
  |---|---|---|---|
  | Claude Code | `~/.claude/skills/` | `.claude/skills/` | `~/.claude` |
  | OpenAI Codex | `~/.agents/skills/` | `.agents/skills/` | `~/.codex` |
  | Cursor | `~/.cursor/skills/` | `.cursor/skills/` | `~/.cursor` |
  | Antigravity CLI | `~/.gemini/config/skills/` | `.agents/skills/` | `~/.gemini` |
  | GitHub Copilot | `~/.copilot/skills/` | `.github/skills/` | `~/.copilot` |
  | ~~Gemini CLI~~ | ~~`~/.gemini/skills/`~~ | ~~`.gemini/skills/`~~ | (removed, C-2) |

- FR-5: The system must let the user choose the scope: user level or project level.
- FR-6: At project level, the system must ask for the project path, pre-filled with the current directory. The path must be an existing directory.
- FR-7: The system must place each skill as `<target>/<skill-name>/`, using one of two methods:
  - Symlink to `skills/<skill-name>` in this repo. This is the default at user level.
  - Recursive copy. This is the default at project level.

  The user can override the default.
- FR-8: Before installing a skill, the system must validate it against the Agent Skills spec:
  - `SKILL.md` starts with YAML frontmatter.
  - `name` is 1–64 characters of `a-z`, `0-9` and `-`. It does not start or end with `-`, does not contain `--`, and equals the folder name.
  - `description` is 1–1024 characters.
  - `compatibility`, if present, is 1–500 characters.

  An invalid skill is reported with its reasons and not installed. Any frontmatter field not in the spec (`name`, `description`, `license`, `compatibility`, `metadata`, `allowed-tools`) triggers a warning but does not block the install.
- FR-9: If `<target>/<skill-name>` already exists, the system must ask for that skill: overwrite or skip. It never overwrites without an answer, except with `--yes`.
- FR-10: At user level, if an agent's home folder (FR-4, last column) does not exist, the system must warn that the agent may not be installed, and create the skills folder only if the user confirms. At project level, it creates the skills folder without asking (C-2).
- FR-11: The system must accept flags that pre-answer the questions:
  - `--agent <list>`
  - `--scope user|project`
  - `--project <path>`
  - `--skill <list|all>`
  - `--copy` or `--link`
  - `--yes`
  - `--dry-run`
  - `--help`

  Any value not given as a flag is asked interactively.
- FR-12: Without a terminal (no TTY), the system must exit with an error if a required value (agent, scope, skill, or project path at project level) is missing. It must not prompt.
- FR-13: `--dry-run` must print every action the system would take, and change nothing on disk.
- FR-14: `uninstall` asks the same questions as `install` for agents, scope, project and skills. It removes `<target>/<skill-name>` only if one of these is true:
  - It is a symlink that resolves into this repo's `skills/`.
  - It is a folder whose `SKILL.md` `name` matches a skill in this repo.

  Each removal needs confirmation, unless `--yes` is given.
- FR-15: At the end of a run, the system must print a summary of each skill × target (FR-17): installed (link or copy), overwritten, skipped, invalid, removed, or failed.
- FR-17: When several selected agents resolve to the same target folder (Codex and Antigravity at project level both use `.agents/skills`), the system must act on that folder once per skill and name all those agents on one summary line (C-2).
- FR-16: `README.md` must document how to run the installer, including its flags and the table of agent paths.

## Acceptance criteria
- FR-1
  - AC-1.1: Given the repo, when `scripts/install.sh --help` runs, then it prints the usage, both subcommands and all the flags, and exits 0.
  - AC-1.2: Given no subcommand, when the script runs, then it behaves as `install`.
  - AC-1.3: Given an unknown subcommand or flag, when the script runs, then it prints the usage to stderr and exits 2.
- FR-2
  - AC-2.1: Given `skills/a/SKILL.md` and `skills/b/` without a `SKILL.md`, when the script lists skills, then only `a` is offered.
  - AC-2.2: Given the script is run from another directory (`cd /tmp && /path/to/repo/scripts/install.sh`), then the skills are still discovered from the repo.
- FR-3
  - AC-3.1: Given 3 valid skills, when the user selects "all", then all 3 are processed.
  - AC-3.2: Given `--skill us2spec`, then no skill question is asked.
  - AC-3.3: Given `--skill nope`, then the script reports that the skill is unknown and exits 2.
- FR-4
  - AC-4.1: Given the agents Cursor and Antigravity CLI at user level, then the skill ends up in `~/.cursor/skills/<name>` and `~/.gemini/config/skills/<name>` (C-2).
  - AC-4.2: Given GitHub Copilot at project level, then the skill ends up in `<project>/.github/skills/<name>`.
  - AC-4.3: Given `--agent foo`, then the script reports that the agent is unknown and exits 2.
- FR-5 / FR-6
  - AC-5.1: Given scope project with the path left empty, then the current directory is used.
  - AC-6.1: Given a project path that does not exist or is not a directory, then the script reports an error. Interactively it asks again; with a flag it exits 2.
- FR-7
  - AC-7.1: Given user scope and no method flag, then `<target>/<name>` is a symlink to `<repo>/skills/<name>`, using an absolute path.
  - AC-7.2: Given project scope and no method flag, then `<target>/<name>` is a regular folder with the same files as `skills/<name>`.
  - AC-7.3: Given `--link` at project scope, then a symlink is created.
- FR-8
  - AC-8.1: Given a skill whose `name` differs from its folder name, then the summary shows it as invalid with that reason, and nothing is written for it.
  - AC-8.2: Given `skills/us2spec`, which has `argument-hint`, then a warning names that field and the skill is installed.
  - AC-8.3: Given a `description` longer than 1024 characters, then the skill is invalid.
- FR-9
  - AC-9.1: Given an existing target, when the user answers "skip", then it is untouched and the summary shows "skipped".
  - AC-9.2: Given an existing target and `--yes`, then it is replaced and the summary shows "overwritten".
- FR-10
  - AC-10.1: Given user level, `~/.cursor` does not exist and the user declines, then nothing is created for Cursor and the summary shows "skipped".
  - AC-10.2: Given project level and `<project>/.cursor` does not exist, then `<project>/.cursor/skills/<name>` is created without a question (C-2).
- FR-11 / FR-12
  - AC-11.1: Given all flags, then the script asks no questions.
  - AC-12.1: Given stdin is not a TTY and `--agent` is missing, then the script prints the missing value to stderr and exits 2.
  - AC-12.2: Given stdin is not a TTY, no `--yes`, and an existing target or missing agent folder, then nothing is changed for that target, the summary shows "skipped: needs --yes", and the script exits 1.
- FR-13
  - AC-13.1: Given `--dry-run`, then each planned action is printed and the file system is unchanged.
- FR-14
  - AC-14.1: Given a symlink installed from this repo, when it is uninstalled and confirmed, then it is removed.
  - AC-14.2: Given `<target>/us2spec` that is a symlink to another location, or a folder without a matching `SKILL.md` name, then it is not removed, and the summary shows "skipped: not from this repo".
- FR-15
  - AC-15.1: Given a run that installs 1 skill to 2 agents, then the summary has 2 lines, one per agent.
  - AC-15.2: Given at least one skill or agent ended as "invalid" or "failed", then the script exits 1. Otherwise it exits 0.
- FR-17
  - AC-17.1: Given Codex and Antigravity at project level and 1 skill, then `<project>/.agents/skills/<name>` is written once, no overwrite question is asked for the second agent, and the summary has one line naming both agents (C-2).
- FR-16
  - AC-16.1: `README.md` has an "Install" section with the command, the flags and the agent path table.

## Business rules, edge cases and errors
- The project path is resolved to an absolute path before any action.
- Symlinks always use an absolute path to the repo's `skills/<name>`.
- When overwriting, the old target is removed first, whether it is a symlink, a file or a folder. Then the new one is created.
- An empty selection (no skills or no agents) prints "nothing to do" and exits 0.
- A `skills/` folder with no valid skills prints "no installable skills" and exits 1.
- If one target fails (for example, permission denied), the system reports it and goes on to the next target.
- Without a TTY and without `--yes`, every confirmation (overwrite, create a missing folder, remove) counts as "skip". It is reported as "skipped: needs --yes" and makes the exit code 1 (D-18).
- `--yes` answers every confirmation with yes: overwrite, create missing folders, and remove on uninstall. It does not choose agents, scope or skills.
- Interactive prompts read from the terminal. Lists are answered as numbers separated by commas or spaces, or `a` for all.

## Out of scope
- Windows-native support (PowerShell or cmd). Users of WSL or Git Bash may work with `--copy`, but this is not tested (D-6).
- Gemini CLI: superseded by Antigravity CLI on 2026-06-18, according to its own docs (C-2).
- Agents other than the 5 in FR-4, such as OpenCode. The paths are kept in one table, so more agents can be added later.
- The shared `~/.agents/skills` folder as a separate target for every agent (D-3). It is used only as Codex's native folder.
- Installing skills from other repos or URLs.
- Updating copied installs automatically. The user re-runs the script.
- Changing `skills/us2spec/SKILL.md` to remove `argument-hint` (D-8).
- Calling the external `skills-ref` validator (D-7).

## Decisions
- D-1: Where does the script live? → `scripts/install.sh` at the repo root, not inside a skill. (In the Agent Skills spec, a skill's `scripts/` folder is for code the agent runs.)
- ~~D-2: Which 5 agents? → Claude Code, OpenAI Codex, Cursor, Gemini CLI and GitHub Copilot.~~ (replaced by D-19, C-2)
- D-3: Targets? → The native folder of each agent, several agents per run, with no shared `.agents` target. (Explicit; possible duplicates are the user's choice.)
- ~~D-4: Agent paths? → The table in FR-4, taken from third-party guides.~~ (replaced by D-20, C-2)
- D-5: Which skills? → The user picks one, several or all from `skills/`.
- D-6: Platform? → Linux and macOS, as one Bash script that needs only POSIX and coreutils tools.
- D-7: Validation? → Checks built into the script; invalid skills are skipped. (No external dependency.)
- D-8: Fields not in the spec, such as `argument-hint`? → Warn but still install. (Claude Code uses `argument-hint`.)
- D-9: Install method? → Symlink by default at user level and copy by default at project level, both overridable. (A symlink at project level would point into one person's clone.)
- D-10: Existing target? → Ask per skill whether to overwrite or skip; `--yes` overwrites.
- D-11: Missing agent folder? → Warn and create it only after confirmation.
- D-12: Flags? → Flags pre-answer questions, and anything missing is asked. Without a TTY, a missing value makes the script exit with an error.
- D-13: What may uninstall remove? → Only installs that come from this repo, after confirmation.
- D-14: Command shape? → One script with the `install` and `uninstall` subcommands.
- D-15: Exit codes? → 0 for success or nothing to do, 1 when any target is invalid or failed, 2 for a usage error.
- D-16: Default project path? → The current working directory.
- D-17: How are lists entered? → Numbers separated by commas or spaces, or `a` for all. Flag lists are separated by commas.
- D-19: Which 5 agents? → Claude Code, OpenAI Codex, Cursor, Antigravity CLI and GitHub Copilot. (Gemini CLI's docs say Antigravity CLI replaced it; OpenCode left out because it also reads `.claude/skills`.)
- D-20: Agent paths? → The FR-4 table. Checked against vendor docs on 2026-12-08:
  - Claude Code: code.claude.com/docs/en/skills.
  - Codex: learn.chatgpt.com/docs/build-skills.
  - Copilot: docs.github.com about-agent-skills.
  - Antigravity: antigravity.google/docs/skills.
  - Cursor: its docs now redirect to docs.grok.com, so its project path comes only from search excerpts of the Cursor docs, and `~/.cursor/skills` from community sources. Cursor is kept, with this risk accepted.
- D-21: The same target for several agents? → Write it once and name all those agents on one summary line.
- D-22: When to check an agent's home folder (FR-10)? → Only at user level. A new project normally has no `.cursor/` or `.github/` folder, so asking there would be noise.
- D-18: What happens to a confirmation when there is no TTY and no `--yes`? → Skip that target, report it, and exit 1. (Safe, and CI notices.)

## Trade-offs and impact on future evolution
- Native folder per agent: explicit and predictable, but a skill can be installed twice for agents that also read `.agents/skills`. Adding a shared target later does not break this.
- Symlinks at user level: `git pull` updates the installed skills, but they break if the clone moves or is deleted.
- Flags are a public CLI: scripts and CI may come to rely on them, so renaming them later is a breaking change.
- Agent paths kept in one table: easy to fix when a vendor changes its path, but the table needs maintenance as the agents evolve.
- Built-in validation is a partial copy of `skills-ref`, and it can drift when the Agent Skills spec changes.
- Uninstall's provenance check: safe, but a copied skill whose `name` was edited after install cannot be removed by the script.

## Open questions
- (none)

## Changes
- C-1 (2026-12-08): Defined what a confirmation does when there is no TTY and no `--yes`. Reason: a gap found while planning. Affects: FR-12 / AC-12.2, business rules, D-18; plan: Phase 1; tasks: none yet. ADR: none.
- C-2 (2026-12-08): The agent paths were checked against vendor docs (T1.1). Gemini CLI was replaced by Antigravity CLI, Cursor's user path was accepted as unverified, shared targets are deduplicated, and the agent home-folder check applies only at user level. Reason: Gemini CLI is superseded, and its docs say so; the Cursor docs cannot be reached. Affects: FR-4, FR-10, FR-15, FR-17 (new), AC-4.1, AC-10.1, AC-10.2 (new), AC-17.1 (new), D-2, D-4, D-19 to D-22; plan: architecture impact, plan D-6 and plan D-7 (new), risks, Phase 1; tasks: T1.1 done, T1.10, T1.11, T1.12, T1.13 and T1.15 changed. ADR: none (the project has no ADRs, and nothing has been implemented or released yet).
