#!/usr/bin/env bash
#
# Enforce the workspace shell/eval policy across Rust and TypeScript sources.
#
# Matches of shell interpreter paths in Rust (`crates/*/src/**/*.rs`) or dynamic
# evaluation (`eval(` / `new Function(`) in TypeScript (`src/**/*.ts`) fail CI
# unless the matching line carries an explicit inline justification marker
# (`// shell-allowed: <reason>` or `// eval-allowed: <reason>`).
set -euo pipefail

status=0

check_pattern() {
  local label="$1"
  local pattern="$2"
  local pathspec="$3"
  local marker_regex="$4"
  local marker_hint="$5"

  local matches=""
  local rc=0
  matches=$(git grep -nE "$pattern" -- "$pathspec") || rc=$?
  if [ "$rc" -gt 1 ]; then
    echo "git grep failed with exit code $rc for $label" >&2
    exit "$rc"
  fi

  if [ -n "$matches" ]; then
    local unallowed=""
    local grep_rc=0
    unallowed=$(printf '%s\n' "$matches" | grep -vE "$marker_regex") || grep_rc=$?
    if [ "$grep_rc" -gt 1 ]; then
      echo "grep failed with exit code $grep_rc while filtering $label" >&2
      exit "$grep_rc"
    fi
    if [ -n "$unallowed" ]; then
      echo "::error::Unmarked $label (add '$marker_hint' or pass argv / bindings directly):" >&2
      printf '%s\n' "$unallowed" >&2
      status=1
    fi
  fi
}

check_pattern \
  "shell path in Rust source" \
  '"/bin/(ba)?sh"|"/usr/bin/(ba)?sh"|"/usr/bin/env"' \
  ':(glob)crates/*/src/**/*.rs' \
  '// shell-allowed:[[:space:]]*[^[:space:]]' \
  '// shell-allowed: <reason>'

check_pattern \
  "eval/Function in TypeScript source" \
  '(^|[^[:alnum:]_.])eval\(|new Function\(' \
  ':(glob)src/**/*.ts' \
  '// eval-allowed:[[:space:]]*[^[:space:]]' \
  '// eval-allowed: <reason>'

exit "$status"
