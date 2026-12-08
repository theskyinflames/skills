#!/usr/bin/env bash
# Install (or uninstall) the skills of this repo into coding agents' skill folders.
# Spec: specs/skill-installer/spec.md. Portable to Bash 3.2 (macOS) and BSD tools.
set -u

REPO_ROOT=$(cd -P "$(dirname "$0")/.." && pwd -P)
SKILLS_DIR="$REPO_ROOT/skills"
AGENT_IDS="claude codex cursor antigravity copilot"
SPEC_FIELDS=" name description license compatibility metadata allowed-tools "

# ---------------------------------------------------------------- agent table
# One table for every agent path (spec FR-4). Vendor docs checked 2026-12-08:
#   claude      https://code.claude.com/docs/en/skills
#   codex       https://learn.chatgpt.com/docs/build-skills
#   cursor      cursor.com/docs/skills (now redirects off-site; user path unverified)
#   antigravity https://antigravity.google/docs/skills
#   copilot     https://docs.github.com/en/copilot/concepts/agents/about-agent-skills
agent_label() {
  case $1 in
    claude) echo "Claude Code" ;;
    codex) echo "OpenAI Codex" ;;
    cursor) echo "Cursor" ;;
    antigravity) echo "Antigravity CLI" ;;
    copilot) echo "GitHub Copilot" ;;
  esac
}

# agent_dir <agent> <user|project> <project-path>
agent_dir() {
  if [ "$2" = user ]; then
    case $1 in
      claude) echo "$HOME/.claude/skills" ;;
      codex) echo "$HOME/.agents/skills" ;;
      cursor) echo "$HOME/.cursor/skills" ;;
      antigravity) echo "$HOME/.gemini/config/skills" ;;
      copilot) echo "$HOME/.copilot/skills" ;;
    esac
  else
    case $1 in
      claude) echo "$3/.claude/skills" ;;
      codex) echo "$3/.agents/skills" ;;
      cursor) echo "$3/.cursor/skills" ;;
      antigravity) echo "$3/.agents/skills" ;;
      copilot) echo "$3/.github/skills" ;;
    esac
  fi
}

# Folder whose presence says the agent is installed (checked at user level only).
agent_home() {
  case $1 in
    claude) echo "$HOME/.claude" ;;
    codex) echo "$HOME/.codex" ;;
    cursor) echo "$HOME/.cursor" ;;
    antigravity) echo "$HOME/.gemini" ;;
    copilot) echo "$HOME/.copilot" ;;
  esac
}

# ---------------------------------------------------------------- output
usage() {
  cat <<'EOF'
Usage: scripts/install.sh [install|uninstall] [options]

Install the skills of this repo for coding agents, at user level or for one
project. Any value not given as an option is asked interactively.

Subcommands:
  install            Install skills (default).
  uninstall          Remove skills that were installed from this repo.

Options:
  --agent <list>     Comma-separated agents: claude, codex, cursor, antigravity, copilot.
  --scope <scope>    user (home folder) or project.
  --project <path>   Project folder for --scope project (default: current directory).
  --skill <list>     Comma-separated skill names, or "all".
  --link             Symlink the skill into the agent folder (default at user level).
  --copy             Copy the skill into the agent folder (default at project level).
  --yes              Answer yes to every confirmation (overwrite, create, remove).
  --dry-run          Print what would be done; change nothing.
  -h, --help         Show this help.

Exit codes: 0 success or nothing to do, 1 a skill or target was invalid,
failed or skipped for lack of --yes, 2 usage error.
EOF
}

die_usage() {
  echo "error: $*" >&2
  echo "Run 'scripts/install.sh --help' for usage." >&2
  exit 2
}

warn() { echo "warning: $*" >&2; }

# ---------------------------------------------------------------- arguments
CMD=install
OPT_AGENTS=""; HAVE_AGENTS=0
OPT_SKILLS=""; HAVE_SKILLS=0
OPT_SCOPE=""
OPT_PROJECT=""; HAVE_PROJECT=0
OPT_METHOD=""
OPT_YES=0
OPT_DRY=0

need_value() { [ $# -ge 2 ] || die_usage "option $1 needs a value"; }

parse_args() {
  local first=1
  while [ $# -gt 0 ]; do
    case $1 in
      install|uninstall)
        [ $first = 1 ] || die_usage "subcommand '$1' must come first"
        CMD=$1 ;;
      --agent) need_value "$@"; OPT_AGENTS=$2; HAVE_AGENTS=1; shift ;;
      --agent=*) OPT_AGENTS=${1#*=}; HAVE_AGENTS=1 ;;
      --skill) need_value "$@"; OPT_SKILLS=$2; HAVE_SKILLS=1; shift ;;
      --skill=*) OPT_SKILLS=${1#*=}; HAVE_SKILLS=1 ;;
      --scope) need_value "$@"; OPT_SCOPE=$2; shift ;;
      --scope=*) OPT_SCOPE=${1#*=} ;;
      --project) need_value "$@"; OPT_PROJECT=$2; HAVE_PROJECT=1; shift ;;
      --project=*) OPT_PROJECT=${1#*=}; HAVE_PROJECT=1 ;;
      --link|--copy)
        [ -z "$OPT_METHOD" ] || [ "$OPT_METHOD" = "${1#--}" ] || die_usage "--link and --copy cannot be used together"
        OPT_METHOD=${1#--} ;;
      --yes) OPT_YES=1 ;;
      --dry-run) OPT_DRY=1 ;;
      -h|--help) usage; exit 0 ;;
      *) die_usage "unknown argument '$1'" ;;
    esac
    first=0
    shift
  done
  case $OPT_SCOPE in
    ""|user|project) ;;
    *) die_usage "--scope must be 'user' or 'project', not '$OPT_SCOPE'" ;;
  esac
}

# Split a comma/space separated list into space separated words, deduplicated.
split_list() {
  local out="" w
  for w in $(echo "$1" | tr ',' ' '); do
    case " $out " in *" $w "*) ;; *) out="$out $w" ;; esac
  done
  echo "${out# }"
}

in_list() { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }

# ---------------------------------------------------------------- interaction
is_interactive() { [ -t 0 ] || [ "${SKILL_INSTALLER_INTERACTIVE:-}" = 1 ]; }

# read_line: read one line of user input into LINE; exit 2 on end of input.
read_line() {
  LINE=""
  if ! IFS= read -r LINE; then
    [ -n "$LINE" ] || { echo >&2; echo "error: no more input" >&2; exit 2; }
  fi
}

# ask_list <title> <items> <labels-function>: sets PICKED to the chosen items.
ask_list() {
  local title=$1 items=$2 labeler=$3 n=0 i item tok ok picked
  echo "$title" >&2
  for item in $items; do
    n=$((n + 1))
    echo "  $n) $($labeler "$item")" >&2
  done
  while :; do
    printf 'Choose numbers (e.g. 1,3), "a" for all, or empty for none: ' >&2
    read_line
    case $LINE in a|A|all) PICKED=$items; return ;; esac
    ok=1; picked=""
    for tok in $(echo "$LINE" | tr ',' ' '); do
      case $tok in *[!0-9]*) ok=0; break ;; esac
      if [ "$tok" -lt 1 ] || [ "$tok" -gt $n ]; then ok=0; break; fi
      i=0
      for item in $items; do
        i=$((i + 1))
        [ $i = "$tok" ] && { in_list "$item" "$picked" || picked="$picked $item"; }
      done
    done
    if [ $ok = 1 ]; then PICKED=${picked# }; return; fi
    echo "Invalid choice '$LINE'." >&2
  done
}

# ask_choice <prompt> <default> <options...>: sets CHOICE.
ask_choice() {
  local prompt=$1 def=$2 o
  shift 2
  while :; do
    printf '%s [%s] (default %s): ' "$prompt" "$(echo "$*" | tr ' ' '/')" "$def" >&2
    read_line
    [ -n "$LINE" ] || LINE=$def
    for o in "$@"; do
      if [ "$LINE" = "$o" ]; then CHOICE=$o; return; fi
    done
    echo "Invalid choice '$LINE'." >&2
  done
}

# ask_yes_no <prompt>: returns 0 for yes.
ask_yes_no() {
  while :; do
    printf '%s [y/n]: ' "$1" >&2
    read_line
    case $LINE in y|Y|yes) return 0 ;; n|N|no) return 1 ;; esac
    echo "Answer y or n." >&2
  done
}

# confirm <prompt>: 0 yes, 1 no, 2 cannot ask (no terminal and no --yes).
confirm() {
  [ $OPT_YES = 1 ] && return 0
  is_interactive || return 2
  ask_yes_no "$1"
}

# resolve_dir <path>: print the absolute physical path, or fail.
resolve_dir() {
  local p=$1
  # shellcheck disable=SC2088 # matching a literal ~ typed by the user
  case $p in "~") p=$HOME ;; "~/"*) p="$HOME/${p#\~/}" ;; esac
  [ -d "$p" ] || return 1
  (cd -P -- "$p" 2>/dev/null && pwd -P)
}

# ---------------------------------------------------------------- skills
discover_skills() {
  local d out=""
  for d in "$SKILLS_DIR"/*/; do
    [ -f "${d}SKILL.md" ] || continue
    d=${d%/}
    out="$out ${d##*/}"
  done
  echo "${out# }"
}

# shellcheck disable=SC2329 # called indirectly by ask_list
skill_label() { echo "$1"; }

# Print the SKILL.md frontmatter as "key<TAB>value" lines, or "!<TAB>reason".
# Supports top-level key: value, quoted values, plain multi-line values and
# block scalars (> and |); nested maps are kept as an opaque value.
frontmatter() {
  awk '
    function flush() { if (key != "") { printf "%s\t%s\n", key, val }; key = "" }
    function unquote(v) {
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) return substr(v, 2, length(v) - 2)
      return v
    }
    NR == 1 { if ($0 != "---") { print "!\tSKILL.md does not start with --- frontmatter"; bad = 1; exit } next }
    $0 == "---" { flush(); closed = 1; exit }
    /^[ \t]*#/ { next }
    /^[A-Za-z0-9_-]+:([ \t]|$)/ {
      flush()
      key = $0; sub(/:.*/, "", key)
      val = $0; sub(/^[^:]*:[ \t]*/, "", val); sub(/[ \t]+$/, "", val)
      block = (val ~ /^[>|][+-]?$/)
      if (block) val = ""; else val = unquote(val)
      next
    }
    /^[ \t]/ || /^$/ {
      if (key == "") next
      line = $0; sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line)
      if (line == "") next
      val = (val == "" ? line : val " " line)
      next
    }
    { print "!\tunsupported frontmatter line " NR ": " $0; bad = 1; exit }
    END { if (!bad && !closed) print "!\tfrontmatter is not closed with ---" }
  ' "$1"
}

# validate_skill <name> [quiet]: sets INVALID_REASON (empty when valid); warns on extra fields.
validate_skill() {
  local skill=$1 quiet=${2:-} fm key val name="" desc="" have_name=0 have_desc=0 compat="" have_compat=0 tab
  local reasons="" extras=""
  tab=$(printf '\t')
  fm=$(frontmatter "$SKILLS_DIR/$skill/SKILL.md")
  while IFS="$tab" read -r key val; do
    [ -n "$key" ] || continue
    case $key in
      "!") reasons="$reasons; $val" ;;
      name) name=$val; have_name=1 ;;
      description) desc=$val; have_desc=1 ;;
      compatibility) compat=$val; have_compat=1 ;;
      *) in_list "$key" "$SPEC_FIELDS" || extras="$extras $key" ;;
    esac
  done <<EOF
$fm
EOF
  if [ -z "$reasons" ]; then
    local re='^[a-z0-9]+(-[a-z0-9]+)*$'
    if [ $have_name = 0 ] || [ -z "$name" ]; then
      reasons="$reasons; missing name"
    else
      [ ${#name} -le 64 ] || reasons="$reasons; name longer than 64 characters"
      [[ $name =~ $re ]] || reasons="$reasons; name '$name' must be lowercase a-z, 0-9 and single hyphens, not at the start or end"
      [ "$name" = "$skill" ] || reasons="$reasons; name '$name' does not match folder '$skill'"
    fi
    if [ $have_desc = 0 ] || [ -z "$desc" ]; then
      reasons="$reasons; missing description"
    elif [ ${#desc} -gt 1024 ]; then
      reasons="$reasons; description is ${#desc} characters (max 1024)"
    fi
    if [ $have_compat = 1 ] && { [ -z "$compat" ] || [ ${#compat} -gt 500 ]; }; then
      reasons="$reasons; compatibility must be 1-500 characters"
    fi
  fi
  INVALID_REASON=${reasons#; }
  if [ -z "$INVALID_REASON" ] && [ -n "$extras" ] && [ -z "$quiet" ]; then
    warn "skill '$skill' has frontmatter fields outside the Agent Skills spec:$extras"
  fi
}

# name field of an installed SKILL.md (for uninstall provenance)
installed_name() {
  [ -f "$1/SKILL.md" ] || return 0
  frontmatter "$1/SKILL.md" | awk -F'\t' '$1 == "name" { print $2; exit }'
}

# ---------------------------------------------------------------- actions
run_action() {
  # run_action <description> <command...>
  local desc=$1
  shift
  if [ $OPT_DRY = 1 ]; then
    echo "[dry-run] $desc"
    return 0
  fi
  "$@"
}

# safe_remove <target-dir> <skill>: remove only <target-dir>/<skill>.
safe_remove() {
  local dir=$1 skill=$2 path
  path="$dir/$skill"
  if [ -z "$dir" ] || [ -z "$skill" ] || [ "$path" = "/" ] || [ "$dir" = "/" ]; then
    echo "refusing to remove '$path'" >&2
    return 1
  fi
  case $skill in */*|.|..) echo "refusing to remove '$path'" >&2; return 1 ;; esac
  if [ -L "$path" ] || [ -f "$path" ]; then
    run_action "remove $path" rm -f -- "$path"
  else
    run_action "remove $path" rm -rf -- "$path"
  fi
}

place_skill() {
  # place_skill <method> <target-dir> <skill>
  local src="$SKILLS_DIR/$3" dest="$2/$3"
  if [ "$1" = link ]; then
    run_action "link $dest -> $src" ln -s "$src" "$dest"
  else
    run_action "copy $src -> $dest" cp -R "$src" "$dest"
  fi
}

# ---------------------------------------------------------------- results
RESULTS=""
EXIT_CODE=0
NL='
'
add_result() {
  # add_result <status> <skill> <agents> <dir>
  RESULTS="$RESULTS$1|$2|$3|$4$NL"
  case $1 in invalid*|failed*|*"needs --yes"*) EXIT_CODE=1 ;; esac
}

print_summary() {
  local status skill agents dir
  echo
  if [ $OPT_DRY = 1 ]; then echo "Summary (dry run, nothing was changed):"; else echo "Summary:"; fi
  while IFS='|' read -r status skill agents dir; do
    [ -n "$status" ] || continue
    if [ -n "$agents" ]; then
      printf '  %-12s -> %s  %s: %s\n' "$skill" "$agents" "$dir" "$status"
    else
      printf '  %-12s %s\n' "$skill" "$status"
    fi
  done <<EOF
$RESULTS
EOF
}

# ---------------------------------------------------------------- main flow
SKILLS=""; AGENTS=""; SCOPE=""; PROJECT=""; METHOD=""

select_values() {
  local all_skills w
  all_skills=$(discover_skills)
  local any_valid=0
  for w in $all_skills; do
    validate_skill "$w" quiet
    [ -n "$INVALID_REASON" ] || any_valid=1
  done
  if [ -z "$all_skills" ] || { [ $any_valid = 0 ] && [ "$CMD" = install ]; }; then
    echo "no installable skills in $SKILLS_DIR" >&2
    exit 1
  fi

  # Check values given as flags before asking anything.
  if [ $HAVE_SKILLS = 1 ]; then
    if [ "$OPT_SKILLS" = all ]; then SKILLS=$all_skills; else
      SKILLS=$(split_list "$OPT_SKILLS")
      for w in $SKILLS; do in_list "$w" "$all_skills" || die_usage "unknown skill '$w' (available: $all_skills)"; done
    fi
  fi
  if [ $HAVE_AGENTS = 1 ]; then
    AGENTS=$(split_list "$OPT_AGENTS")
    for w in $AGENTS; do in_list "$w" "$AGENT_IDS" || die_usage "unknown agent '$w' (available: $AGENT_IDS)"; done
  fi
  SCOPE=$OPT_SCOPE
  if [ $HAVE_PROJECT = 1 ]; then
    if [ "$SCOPE" = user ]; then
      warn "--project is ignored with --scope user"
    else
      PROJECT=$(resolve_dir "$OPT_PROJECT") || die_usage "project path '$OPT_PROJECT' is not an existing directory"
    fi
  fi

  # Missing values: ask, or fail when there is no terminal.
  local missing=""
  [ $HAVE_SKILLS = 1 ] || missing="$missing --skill"
  [ $HAVE_AGENTS = 1 ] || missing="$missing --agent"
  [ -n "$SCOPE" ] || missing="$missing --scope"
  [ "$SCOPE" != project ] || [ -n "$PROJECT" ] || missing="$missing --project"
  if [ -n "$missing" ] && ! is_interactive; then
    die_usage "missing$missing (no terminal to ask)"
  fi

  if [ $HAVE_SKILLS = 0 ]; then
    ask_list "Skills to $CMD:" "$all_skills" skill_label
    SKILLS=$PICKED
  fi
  if [ $HAVE_AGENTS = 0 ]; then
    ask_list "Agents:" "$AGENT_IDS" agent_choice_label
    AGENTS=$PICKED
  fi
  if [ -z "$SKILLS" ] || [ -z "$AGENTS" ]; then
    echo "nothing to do"
    exit 0
  fi
  if [ -z "$SCOPE" ]; then
    ask_choice "Scope" user user project
    SCOPE=$CHOICE
  fi
  if [ "$SCOPE" = project ] && [ -z "$PROJECT" ]; then
    local def
    def=$(pwd -P)
    while :; do
      printf 'Project path (default %s): ' "$def" >&2
      read_line
      [ -n "$LINE" ] || LINE=$def
      PROJECT=$(resolve_dir "$LINE") && break
      echo "'$LINE' is not an existing directory." >&2
    done
  fi
  if [ "$CMD" = install ]; then
    local def_method=link
    [ "$SCOPE" = user ] || def_method=copy
    if [ -n "$OPT_METHOD" ]; then
      METHOD=$OPT_METHOD
    elif is_interactive; then
      ask_choice "Install method" "$def_method" link copy
      METHOD=$CHOICE
    else
      METHOD=$def_method
    fi
  fi
}

# shellcheck disable=SC2329 # called indirectly by ask_list
agent_choice_label() { echo "$(agent_label "$1") ($1)"; }

# Group the selected agents by target folder (spec FR-17).
# Sets T_COUNT, T_DIR[i], T_AGENTS[i] (comma separated agent ids).
build_targets() {
  local a d i found
  T_COUNT=0
  for a in $AGENTS; do
    d=$(agent_dir "$a" "$SCOPE" "$PROJECT")
    found=-1
    i=0
    while [ $i -lt $T_COUNT ]; do
      [ "${T_DIR[$i]}" = "$d" ] && found=$i
      i=$((i + 1))
    done
    if [ $found -ge 0 ]; then
      T_AGENTS[found]="${T_AGENTS[$found]},$a"
    else
      T_DIR[T_COUNT]=$d
      T_AGENTS[T_COUNT]=$a
      T_COUNT=$((T_COUNT + 1))
    fi
  done
}

# ensure_target <i>: make sure the target folder exists, else set SKIP_STATUS and fail.
ensure_target() {
  local dir=${T_DIR[$1]} agent home rc
  SKIP_STATUS=""
  [ -d "$dir" ] && return 0
  if [ "$SCOPE" = user ]; then
    agent=${T_AGENTS[$1]%%,*}
    home=$(agent_home "$agent")
    if [ ! -d "$home" ]; then
      warn "$home not found: $(agent_label "$agent") may not be installed."
      confirm "Create $dir anyway?"
      rc=$?
      [ $rc = 1 ] && { SKIP_STATUS="skipped: agent not installed"; return 1; }
      [ $rc = 2 ] && { SKIP_STATUS="skipped: needs --yes (agent folder $home missing)"; return 1; }
    fi
  fi
  run_action "create $dir" mkdir -p -- "$dir" || { SKIP_STATUS="failed: cannot create $dir"; return 1; }
  return 0
}

do_install() {
  local i s dir agents dest status rc
  local valid=""
  for s in $SKILLS; do
    validate_skill "$s"
    if [ -n "$INVALID_REASON" ]; then
      add_result "invalid: $INVALID_REASON" "$s" "" ""
    else
      valid="$valid $s"
    fi
  done
  build_targets
  i=0
  while [ $i -lt $T_COUNT ]; do
    dir=${T_DIR[$i]}
    agents=${T_AGENTS[$i]}
    if ! ensure_target $i; then
      for s in $valid; do add_result "$SKIP_STATUS" "$s" "$agents" "$dir"; done
      i=$((i + 1))
      continue
    fi
    for s in $valid; do
      dest="$dir/$s"
      if [ -e "$dest" ] || [ -L "$dest" ]; then
        confirm "$dest already exists. Overwrite?"
        rc=$?
        if [ $rc = 1 ]; then add_result "skipped" "$s" "$agents" "$dir"; continue; fi
        if [ $rc = 2 ]; then add_result "skipped: needs --yes (already exists)" "$s" "$agents" "$dir"; continue; fi
        status="overwritten ($METHOD)"
        if ! safe_remove "$dir" "$s"; then add_result "failed: cannot remove $dest" "$s" "$agents" "$dir"; continue; fi
      else
        status="installed ($METHOD)"
      fi
      if place_skill "$METHOD" "$dir" "$s"; then
        add_result "$status" "$s" "$agents" "$dir"
      else
        add_result "failed: cannot write $dest" "$s" "$agents" "$dir"
      fi
    done
    i=$((i + 1))
  done
}

# from_this_repo <path> <skill>: true if <path> was installed from this repo.
from_this_repo() {
  local path=$1 skill=$2 target resolved
  if [ -L "$path" ]; then
    target=$(readlink "$path")
    case $target in /*) ;; *) target="$(dirname "$path")/$target" ;; esac
    resolved=$(cd -P -- "$target" 2>/dev/null && pwd -P) || resolved=$target
    case $resolved in "$SKILLS_DIR"/*) return 0 ;; esac
    return 1
  fi
  [ -d "$path" ] && [ "$(installed_name "$path")" = "$skill" ]
}

do_uninstall() {
  local i s dir agents dest rc
  build_targets
  i=0
  while [ $i -lt $T_COUNT ]; do
    dir=${T_DIR[$i]}
    agents=${T_AGENTS[$i]}
    for s in $SKILLS; do
      dest="$dir/$s"
      if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
        add_result "skipped: not installed" "$s" "$agents" "$dir"; continue
      fi
      if ! from_this_repo "$dest" "$s"; then
        add_result "skipped: not from this repo" "$s" "$agents" "$dir"; continue
      fi
      confirm "Remove $dest?"
      rc=$?
      if [ $rc = 1 ]; then add_result "skipped" "$s" "$agents" "$dir"; continue; fi
      if [ $rc = 2 ]; then add_result "skipped: needs --yes" "$s" "$agents" "$dir"; continue; fi
      if safe_remove "$dir" "$s"; then
        add_result "removed" "$s" "$agents" "$dir"
      else
        add_result "failed: cannot remove $dest" "$s" "$agents" "$dir"
      fi
    done
    i=$((i + 1))
  done
}

main() {
  parse_args "$@"
  select_values
  if [ "$CMD" = install ]; then do_install; else do_uninstall; fi
  print_summary
  exit $EXIT_CODE
}

main "$@"
