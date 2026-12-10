# Custom Skills

A set of custom skills I create and use daily to automate and standardize development workflows.

## Added skills

| Skill | Description |
| --- | --- |
| [`agent-system-prompt`](./skills/agent-system-prompt/SKILL.md) | Designs, writes, and reviews system prompts for tool-using AI agents, with interviews, testable criteria, guardrail checks, and evaluation cases. |
| [`us2spec`](./skills/us2spec/SKILL.md) | Turns a user story into an approved spec-driven development specification: `spec.md`, `plan.md`, and `tasks.md`. It also supports amendments to existing specifications. |

## Install

Skills follow the [Agent Skills specification](https://agentskills.io/specification). `scripts/install.sh` installs them for one or more agents, either at user level (all your projects) or into one project. It runs on Linux and macOS (Bash 3.2 or later), with no other dependencies.

Run it with no options and it asks for everything:

```sh
git clone <this repo> && cd skills
scripts/install.sh
```

Or pass the answers as options, for example to install `us2spec` for Claude Code and Codex in your home folder:

```sh
scripts/install.sh --agent claude,codex --scope user --skill us2spec
```

To remove skills installed from this repo:

```sh
scripts/install.sh uninstall --agent claude --scope user --skill us2spec
```

| Option | Meaning |
| --- | --- |
| `install` / `uninstall` | Subcommand. The default is `install`. |
| `--agent <list>` | Comma-separated agents: `claude`, `codex`, `cursor`, `antigravity`, `copilot`. |
| `--scope user\|project` | Install into your home folder, or into a project. |
| `--project <path>` | The project folder for `--scope project`. The default is the current directory. |
| `--skill <list\|all>` | Comma-separated skill names, or `all`. |
| `--link` / `--copy` | Symlink or copy the skill. The default is a link at user level and a copy at project level. |
| `--yes` | Answer yes to every confirmation: overwrite, create a missing agent folder, remove. |
| `--dry-run` | Print what would be done, and change nothing. |
| `--help` | Show usage. |

Any value you don't pass is asked for. Without a terminal (in CI, for example), a missing value is an error, and anything that needs a confirmation is skipped unless you pass `--yes`.

| Agent | `--agent` | User level | Project level |
| --- | --- | --- | --- |
| Claude Code | `claude` | `~/.claude/skills/` | `.claude/skills/` |
| OpenAI Codex | `codex` | `~/.agents/skills/` | `.agents/skills/` |
| Cursor | `cursor` | `~/.cursor/skills/` | `.cursor/skills/` |
| Antigravity CLI | `antigravity` | `~/.gemini/config/skills/` | `.agents/skills/` |
| GitHub Copilot | `copilot` | `~/.copilot/skills/` | `.github/skills/` |

Notes:

- **Updates:** a linked skill updates with `git pull`. A copied skill needs the installer run again.
- **Shared folder:** Codex and Antigravity share `.agents/skills/` at project level, so the skill is written there once.
- **Cursor:** the Cursor user-level path could not be checked against Cursor's docs.
- **Validation:** before installing, the script checks each skill's `SKILL.md` frontmatter against the spec. Invalid skills are skipped. Fields outside the spec, such as Claude Code's `argument-hint`, only produce a warning.
- **Uninstall:** it removes only skills installed from this repo.

Exit codes: `0` success or nothing to do; `1` a skill was invalid, a target failed, or a step was skipped for lack of `--yes`; `2` usage error.

### Tests

```sh
bash tests/install_test.sh
```
