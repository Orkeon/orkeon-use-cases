#!/usr/bin/env bash
# Usage: ./examples/run-example.sh <category/use-case> [--settings path/to/appsettings.json]
# Ex:    ./examples/run-example.sh 01-teams/01-teams-bot
# Ex:    ./examples/run-example.sh 01-teams/01-teams-bot --settings path/to/appsettings.json
set -euo pipefail

EXAMPLE_PATH="$1"
shift
SETTINGS=""

# Parse optional --settings
while [[ $# -gt 0 ]]; do
    case "$1" in
        --settings|-s) SETTINGS="$2"; shift 2 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# A launcher runs from the use case's own folder: a relative --settings path is made absolute.
SETTINGS_ARG=()
if [ -n "$SETTINGS" ]; then
    SETTINGS_ARG=(--settings "$(cd "$(dirname "$SETTINGS")" && pwd)/$(basename "$SETTINGS")")
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LAUNCHER="$SCRIPT_DIR/${EXAMPLE_PATH}/run.sh"
EXAMPLE_DIR="$SCRIPT_DIR/${EXAMPLE_PATH}"

if [ ! -f "$LAUNCHER" ]; then
  # A use case without mounts.json ships no launcher: run its crew with the orkeon CLI.
  if [ -f "$EXAMPLE_DIR/crew/crew.ork.ts" ]; then
    echo "Running $EXAMPLE_PATH with the orkeon CLI (TypeScript crew)..."
    exec orkeon run "$EXAMPLE_DIR/crew/crew.ork.ts" ${SETTINGS_ARG[@]+"${SETTINGS_ARG[@]}"}
  fi
  # A YAML crew keeps its agents/tasks in sibling folders, so its config.yaml
  # is only the crew settings: the runner must be given the DIRECTORY, not the file.
  if [ -f "$EXAMPLE_DIR/crew/config.yaml" ]; then
    echo "Running $EXAMPLE_PATH with the orkeon CLI (YAML crew)..."
    if [ -d "$EXAMPLE_DIR/crew/agents" ] || [ -d "$EXAMPLE_DIR/crew/tasks" ]; then
      exec orkeon run "$EXAMPLE_DIR/crew" ${SETTINGS_ARG[@]+"${SETTINGS_ARG[@]}"}
    fi
    exec orkeon run "$EXAMPLE_DIR/crew/config.yaml" ${SETTINGS_ARG[@]+"${SETTINGS_ARG[@]}"}
  fi
  echo "ERROR: neither a launcher nor a crew found under $EXAMPLE_DIR" >&2
  exit 1
fi

echo "Running $EXAMPLE_PATH through its launcher..."
exec "$LAUNCHER" ${SETTINGS_ARG[@]+"${SETTINGS_ARG[@]}"}
