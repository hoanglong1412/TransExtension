#!/usr/bin/env bash
#
# Claude Code PostToolUse hook: lint a Markdown file right after Claude edits it.
# The host has no Node, so markdownlint runs inside the project's Dev Container
# through `docker exec`.
#
#   Outcome                                     Exit  Who sees it
#   ------------------------------------------  ----  -------------------------
#   not a .md file, or no lint errors            0    nobody
#   Docker / container / markdownlint missing    0    the user (systemMessage)
#   lint errors                                  2    Claude, which fixes them

# Path of the edited file relative to the project root, used in messages.
REL_PATH=""

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

to_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# Forward slashes, no trailing slash: E:\AI\X\ -> E:/AI/X
normalize_path() { printf '%s' "$1" | sed 's#\\#/#g; s#/$##'; }

# Tell the user why lint did not run, without blocking Claude.
skip() {
  printf '{"systemMessage": "Markdown lint skipped for %s: %s"}\n' "$REL_PATH" "$1"
  exit 0
}

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

# Read the hook JSON from stdin and print tool_input.file_path.
# The host has no jq or node, so a grep/sed match stands in for a JSON parser.
edited_file_path() {
  grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -n 1 \
    | sed -E 's/^"file_path"[[:space:]]*:[[:space:]]*"//; s/"$//; s#\\\\#/#g'
}

is_markdown() {
  case "$1" in
    *.md | *.MD) return 0 ;;
    *) return 1 ;;
  esac
}

project_root() {
  normalize_path "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
}

# Print FILE relative to PROJECT; fail if FILE is outside PROJECT.
# Compared case-insensitively, like Windows paths.
relative_to() {
  local project=$1 file=$2
  case "$(to_lower "$file")" in
    "$(to_lower "$project")"/*) printf '%s' "${file:${#project}+1}" ;;
    *) return 1 ;;
  esac
}

# Print the Docker CLI path: from PATH, or Docker Desktop's default install folder.
find_docker() {
  command -v docker && return 0

  if [ -n "$LOCALAPPDATA" ] && command -v cygpath >/dev/null 2>&1; then
    local candidate
    candidate="$(cygpath -u "$LOCALAPPDATA")/Programs/DockerDesktop/resources/bin/docker.exe"
    [ -x "$candidate" ] && printf '%s' "$candidate" && return 0
  fi
  return 1
}

# Print "id|local folder" for each running Dev Container; fail if Docker is not running.
list_dev_containers() {
  local docker=$1
  "$docker" ps --filter "label=devcontainer.local_folder" \
    --format '{{.ID}}|{{.Label "devcontainer.local_folder"}}' 2>/dev/null
}

# Print the id of the Dev Container opened from PROJECT (its label holds a Windows path).
pick_container() {
  local containers=$1 project=$2 id folder
  while IFS='|' read -r id folder; do
    folder=$(normalize_path "$folder")
    if [ -n "$id" ] && [ "$(to_lower "$folder")" = "$(to_lower "$project")" ]; then
      printf '%s' "$id"
      return 0
    fi
  done <<< "$containers"
  return 1
}

# Run markdownlint on REL_PATH inside the container and print its output.
# MSYS_NO_PATHCONV stops Git Bash from rewriting /workspaces/... into a Windows path.
run_markdownlint() {
  local docker=$1 container=$2 project=$3
  MSYS_NO_PATHCONV=1 "$docker" exec -u node -w "/workspaces/${project##*/}" "$container" \
    npx --no-install markdownlint-cli2 "$REL_PATH" 2>&1
}

# Keep only real lint results: "file:line[:col] error ...". Fails if there are none.
lint_errors() {
  printf '%s\n' "$1" | grep -E '^[^ ]+:[0-9]+(:[0-9]+)? error '
}

# Send the errors to Claude: Claude Code passes stderr to Claude on exit code 2.
report_to_claude() {
  {
    echo "Markdown lint errors in $REL_PATH. Fix them:"
    printf '%s\n' "$1"
  } >&2
  exit 2
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
  local file project docker containers container output errors

  # 1. Which file was edited? Only Markdown inside the project is linted.
  file=$(edited_file_path)
  is_markdown "$file" || exit 0

  project=$(project_root)
  REL_PATH=$(relative_to "$project" "$file") || exit 0

  # 2. Find Docker and this project's Dev Container; if missing, tell the user.
  docker=$(find_docker) \
    || skip "Docker CLI not found."
  containers=$(list_dev_containers "$docker") \
    || skip "Docker is not running. Start Docker Desktop."
  container=$(pick_container "$containers" "$project") \
    || skip "Dev Container is not running. Reopen the project in the container."

  # 3. Lint. Clean file: done.
  output=$(run_markdownlint "$docker" "$container" "$project") && exit 0

  # 4. Lint errors go to Claude; any other failure is reported to the user.
  errors=$(lint_errors "$output") \
    || skip "markdownlint could not run. Run npm install in the Dev Container."
  report_to_claude "$errors"
}

main
