#!/usr/bin/env bash
# common.sh — shared helpers for setup-agent-profile.sh: prompts, prerequisite
# checks, manifest-driven module copy, .env handling, and the one shared
# skill-install path (npx skills, used by every harness). Sourced, not run
# directly — expects REPO_ROOT and MANIFEST to already be set by the caller.

DRY_RUN="${DRY_RUN:-false}"

# ─── Source-repo resolution ───────────────────────────────────────────────────
# This script now lives inside skills/guildos-ops/scripts/, which travels
# with the guildos-ops skill — including into a working directory it was
# installed into via `npx skills add`, where there is no guild-os checkout
# relative to this file anymore. resolve_source_repo() finds the guild-os
# checkout to copy modules FROM, trying in order:
#   1. an explicit --source-repo
#   2. (the common case, running from inside guild-os itself) walking up
#      from SCRIPT_DIR looking for a directory containing both
#      pyproject.toml and src/guild/ — guild-os's own root marker, chosen
#      because neither file alone is a reliable signal (lots of repos have
#      a pyproject.toml) but the pair is
#   3. downloading hackathon/guild-os from GitHub into a local cache (see
#      fetch_source_repo_cache() below) — for a standalone install with no
#      local checkout anywhere nearby
GUILD_OS_REPO_TARBALL_URL="https://codeload.github.com/santteegt/ai-web3-school-cohort-0/tar.gz/refs/heads/main"
GUILD_OS_REPO_TARBALL_SUBDIR="ai-web3-school-cohort-0-main/hackathon/guild-os"
GUILD_OS_SOURCE_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/guildos-ops/guild-os-source"
REFRESH_SOURCE_CACHE="${REFRESH_SOURCE_CACHE:-false}"

_is_guild_os_checkout() {
  [[ -f "$1/pyproject.toml" && -d "$1/src/guild" ]]
}

# Downloads a GitHub tarball and extracts just the hackathon/guild-os
# subtree into $1 — not a `git clone` (even a sparse one): this script has
# never required `git` as a prerequisite, a sparse/partial clone still needs
# a git-version floor (2.25+) with its own fallback matrix, and since this
# cache is read-only afterwards (resolve_source_repo() never writes back to
# it), losing .git history costs nothing — refreshing just means
# re-downloading. `tar --strip-components` works identically on GNU tar and
# macOS's bundled bsdtar, so this needs no GNU-only tooling. Deliberately
# NOT run through run()/run_in_dir()'s </dev/null redirection — that
# protects against a command reading this script's own inherited stdin
# (npx skills add's TUI in the confirmed skills-loop bug), but here stdin
# must stay wired from curl into tar, or the pipeline breaks. The dry-run
# echo below goes to stderr, not stdout — this function is always called
# from inside fetch_source_repo_cache(), whose own stdout is captured via
# $(...) by resolve_source_repo() to get the resolved path; anything else
# written to stdout here would silently corrupt that captured value.
_download_and_extract_source_repo() {
  local dest="$1"
  if [[ "$DRY_RUN" == true ]]; then
    echo "+ curl -fsSL '$GUILD_OS_REPO_TARBALL_URL' | tar -xz -C '$dest' --strip-components=3 '$GUILD_OS_REPO_TARBALL_SUBDIR'" >&2
    return 0
  fi
  curl -fsSL "$GUILD_OS_REPO_TARBALL_URL" \
    | tar -xz -C "$dest" --strip-components=3 "$GUILD_OS_REPO_TARBALL_SUBDIR"
}

# Third fallback for resolve_source_repo(): reuse a previously-downloaded
# cache, or ask before fetching a fresh one. Never fetches silently — this
# script has no other unattended network action either (the caw/moloch-agent
# CLI installers were deliberately moved to skill onboarding flows instead
# of a curl|bash this script runs itself; same posture here). Echoes the
# resolved path on success, prints nothing to stdout and returns non-zero on
# any failure (missing confirmation, network failure, bad archive) so the
# caller falls through to the existing --source-repo error message.
fetch_source_repo_cache() {
  if [[ "$REFRESH_SOURCE_CACHE" == true ]]; then
    run rm -rf "$GUILD_OS_SOURCE_CACHE_DIR" 1>&2
  fi

  if _is_guild_os_checkout "$GUILD_OS_SOURCE_CACHE_DIR"; then
    echo "$GUILD_OS_SOURCE_CACHE_DIR"
    return 0
  fi

  echo "No local guild-os checkout found and no --source-repo given." >&2
  if [[ "$DRY_RUN" != true ]]; then
    confirm "Download hackathon/guild-os from github.com/santteegt/ai-web3-school-cohort-0 into $GUILD_OS_SOURCE_CACHE_DIR?" || return 1
  fi

  require_cli curl "https://curl.se — should already be present on macOS/Linux"
  require_cli tar "should already be present on macOS/Linux"

  run rm -rf "$GUILD_OS_SOURCE_CACHE_DIR" 1>&2
  run mkdir -p "$GUILD_OS_SOURCE_CACHE_DIR" 1>&2
  _download_and_extract_source_repo "$GUILD_OS_SOURCE_CACHE_DIR" || return 1

  if [[ "$DRY_RUN" == true ]]; then
    echo "$GUILD_OS_SOURCE_CACHE_DIR"
    return 0
  fi

  if _is_guild_os_checkout "$GUILD_OS_SOURCE_CACHE_DIR"; then
    echo "$GUILD_OS_SOURCE_CACHE_DIR"
    return 0
  fi

  echo "ERROR: downloaded archive did not contain a valid guild-os checkout." >&2
  return 1
}

resolve_source_repo() {
  local override="$1"

  if [[ -n "$override" ]]; then
    if _is_guild_os_checkout "$override"; then
      (cd "$override" && pwd)
      return 0
    fi
    echo "ERROR: --source-repo '$override' doesn't look like a guild-os checkout" >&2
    echo "(expected both pyproject.toml and src/guild/ under it)." >&2
    exit 1
  fi

  local dir="$SCRIPT_DIR"
  while [[ "$dir" != "/" ]]; do
    if _is_guild_os_checkout "$dir"; then
      echo "$dir"
      return 0
    fi
    dir="$(dirname "$dir")"
  done

  local cached
  if cached="$(fetch_source_repo_cache)"; then
    echo "$cached"
    return 0
  fi

  echo "ERROR: could not find a guild-os checkout by walking up from $SCRIPT_DIR," >&2
  echo "and the GitHub download above was declined, failed, or was skipped" >&2
  echo "(looked for a directory containing both pyproject.toml and src/guild/)." >&2
  echo "Pass --source-repo <path-to-guild-os-checkout> explicitly, or re-run to" >&2
  echo "be asked about the download again (add --refresh-source-cache to force" >&2
  echo "a fresh download instead of reusing $GUILD_OS_SOURCE_CACHE_DIR)." >&2
  exit 1
}

# ─── Dry-run wrapper ─────────────────────────────────────────────────────────
# Every side-effecting call in this script goes through run() so --dry-run
# exercises the full control flow (prompts, manifest parsing, jq loops) and
# prints the exact commands it would issue, without touching any harness.
#
# `</dev/null` is deliberate, not incidental: none of these commands (cp,
# rsync, uv sync, <harness> mcp add, npx skills add) are meant to read
# stdin — they're all driven by flags (--yes/-y) specifically so this script
# can run them unattended. Confirmed the hard way: `npx skills add ...
# --yes` still touches inherited stdin during its TUI, and when this
# script's own stdin is a finite pipe (e.g. `printf 'y\n...' | ./setup...`)
# with one line of slack left over after the interactive prompts above are
# satisfied, that leftover line gets silently consumed by the first skill
# install, starving every skill after it — no error, no exit-code failure,
# just fewer skills installed than the manifest declares. Detaching stdin
# here removes the whole class of "which npx tool reads how much of my
# leftover input" bug, whether it happens today or is introduced by a
# future manifest entry.
run() {
  if [[ "$DRY_RUN" == true ]]; then
    echo "+ $*"
  else
    "$@" </dev/null
  fi
}

# Like run(), but executes the command with CWD set to $1 first. Dry-run
# mode never actually `cd`s (the target working directory may not exist yet
# — module copy is itself skipped under --dry-run) — it just prints what
# would run, prefixed with the intended directory, so a plain `(cd "$dir" &&
# run ...)` at the call site would fail with "No such file or directory"
# on a dry run against a not-yet-created workdir.
run_in_dir() {
  local dir="$1"
  shift
  if [[ "$DRY_RUN" == true ]]; then
    echo "+ (cd $dir && $*)"
  else
    (cd "$dir" && "$@" </dev/null)
  fi
}

# ─── Prerequisite checks ──────────────────────────────────────────────────────

require_cli() {
  local bin="$1" hint="$2"
  command -v "$bin" >/dev/null 2>&1 || {
    echo "ERROR: '$bin' is required but not found on PATH."
    echo "Install: $hint"
    exit 1
  }
}

require_harness_cli() {
  case "$1" in
    claude-code) require_cli claude "https://code.claude.com/docs — install Claude Code" ;;
    hermes) require_cli hermes "https://github.com/nousresearch/hermes-agent" ;;
    openclaw) require_cli openclaw "https://github.com/openclaw/openclaw" ;;
    *)
      echo "ERROR: unknown harness '$1'."
      exit 1
      ;;
  esac
}

# ─── Prompts ───────────────────────────────────────────────────────────────

confirm() {
  local prompt="$1" reply
  read -r -p "$prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

# prompt_choice "Label" opt1 opt2 ... — prints the menu to stderr, the chosen
# value to stdout (so callers can do VAR=$(prompt_choice ...) safely).
prompt_choice() {
  local label="$1"
  shift
  local -a options=("$@")
  echo "$label:" >&2
  local i=1
  for opt in "${options[@]}"; do
    echo "  $i) $opt" >&2
    i=$((i + 1))
  done
  local choice
  while true; do
    read -r -p "Enter number [1-${#options[@]}]: " choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#options[@]})); then
      echo "${options[$((choice - 1))]}"
      return 0
    fi
    echo "Invalid choice." >&2
  done
}

prompt_path() {
  local label="$1" path
  read -r -p "$label: " path
  echo "$path"
}

check_workdir_outside_repo() {
  local resolved="$1"
  if [[ "$resolved" == "$REPO_ROOT" || "$resolved" == "$REPO_ROOT"/* ]]; then
    echo "ERROR: working directory must be outside $REPO_ROOT (got $resolved)."
    echo "This script copies guild-os modules INTO the working directory —"
    echo "targeting the repo itself (or a path inside it) would copy files onto themselves."
    exit 1
  fi
}

# ─── Manifest accessors (shared[] + profiles.<profile>[], merged) ───────────

manifest_files() {
  local profile="$1"
  jq -r --arg p "$profile" '.shared.files[], .profiles[$p].files[]' "$MANIFEST"
}

manifest_mcp_servers() {
  local profile="$1"
  jq -c --arg p "$profile" '.shared.mcp_servers[], .profiles[$p].mcp_servers[]' "$MANIFEST"
}

manifest_skills() {
  local profile="$1"
  jq -c --arg p "$profile" '.shared.skills[], .profiles[$p].skills[]' "$MANIFEST"
}

manifest_cli_dependencies() {
  local profile="$1"
  jq -c --arg p "$profile" '.shared.known_cli_dependencies[], .profiles[$p].known_cli_dependencies[]' "$MANIFEST"
}

manifest_a2a_services() {
  local profile="$1"
  jq -c --arg p "$profile" '(.profiles[$p].a2a_services // [])[]' "$MANIFEST"
}

# ─── Module copy ─────────────────────────────────────────────────────────────
# Scoped strictly to manifest-declared paths — .venv/, logs/, output/, .env,
# and the install marker are never manifest entries, so they're structurally
# untouched here regardless of overwrite mode.

copy_manifest_files() {
  local workdir="$1" profile="$2"
  local rel
  while IFS= read -r rel; do
    local src="$REPO_ROOT/$rel"
    local dest="$workdir/$rel"
    if [[ ! -e "$src" ]]; then
      echo "WARNING: manifest path '$rel' not found in $REPO_ROOT — skipping."
      continue
    fi
    run mkdir -p "$(dirname "$dest")"
    if [[ -d "$src" ]]; then
      if command -v rsync >/dev/null 2>&1; then
        run rsync -a --delete "$src/" "$dest/"
      else
        echo "NOTE: rsync not found — falling back to cp -R (stale removed files won't be cleaned up)."
        run rm -rf "$dest"
        run cp -R "$src" "$dest"
      fi
    else
      run cp "$src" "$dest"
    fi
  done < <(manifest_files "$profile")
}

# ─── .env handling — its own confirmation, never derived from OVERWRITE_MODULES ──

sync_env_file() {
  local workdir="$1"
  if [[ ! -f "$workdir/.env" ]]; then
    run cp "$REPO_ROOT/.env.example" "$workdir/.env"
    echo "Created .env from .env.example — fill in secrets before running."
  else
    echo "An .env already exists at $workdir/.env."
    if confirm "Overwrite it with a fresh .env.example? This DESTROYS any credentials already entered."; then
      run cp "$REPO_ROOT/.env.example" "$workdir/.env"
    else
      echo "Leaving existing .env untouched."
    fi
  fi
}

# Reads the given env var NAMES out of <workdir>/.env (KEY=VALUE lines) and
# prints "NAME=VALUE" pairs, one per line, skipping names with no value set —
# used to build --env flags for harnesses that don't inherit the shell env.
resolve_env_values() {
  local workdir="$1"
  shift
  local env_file="$workdir/.env"
  [[ -f "$env_file" ]] || return 0
  local name value
  for name in "$@"; do
    value=$(grep -E "^${name}=" "$env_file" | tail -n1 | cut -d= -f2-)
    [[ -n "$value" ]] && echo "${name}=${value}"
  done
}

# ─── Skills — one shared mechanism for every harness (npx skills) ───────────

install_skill_via_npx() {
  local skill_json="$1" harness="$2" workdir="$3"
  local kind name agent_id
  kind=$(jq -r '.kind' <<<"$skill_json")
  name=$(jq -r '.name' <<<"$skill_json")
  agent_id=$(jq -r --arg h "$harness" '.harness_agent_ids[$h]' "$MANIFEST")

  local -a cmd=(npx skills add)
  if [[ "$kind" == "skill_local" ]]; then
    local source_path
    source_path=$(jq -r '.source_path' <<<"$skill_json")
    cmd+=("$REPO_ROOT/$source_path" --copy)
  else
    local source skill_filter
    source=$(jq -r '.source' <<<"$skill_json")
    skill_filter=$(jq -r '.skill_filter // empty' <<<"$skill_json")
    cmd+=("$source")
    [[ -n "$skill_filter" ]] && cmd+=(--skill "$skill_filter")
  fi
  cmd+=(--agent "$agent_id" --yes)

  echo "Installing skill '$name' for $harness..."
  run_in_dir "$workdir" "${cmd[@]}"
}

# ─── CLI-dependency status (informational only — no auto-install) ──────────
# The cobo-agentic-wallet / moloch-skills skills installed above carry their
# own onboarding instructions for these tools; this just reports whether
# they're already on PATH and points at the skill that covers them if not.

print_cli_dependency_status() {
  local profile="$1"
  local dep_json name check skill
  while IFS= read -r dep_json; do
    name=$(jq -r '.name' <<<"$dep_json")
    check=$(jq -r '.check_command' <<<"$dep_json")
    skill=$(jq -r '.covered_by_skill' <<<"$dep_json")
    if eval "$check" >/dev/null 2>&1; then
      echo "  [ok] $name found on PATH"
    else
      echo "  [ ] $name not found — ask your harness to follow the '$skill' skill's onboarding instructions."
    fi
  done < <(manifest_cli_dependencies "$profile")
}
