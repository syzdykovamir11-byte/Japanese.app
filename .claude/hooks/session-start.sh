#!/bin/bash
# Installs the builder/designer skill kits in Claude Code cloud sessions.
# Skips when install-kits.sh is unchanged since the last successful run.
set -uo pipefail
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0

dir="$(cd "$(dirname "$0")" && pwd)"
marker="$HOME/.claude/.kits-installed.sha256"
want="$(sha256sum "$dir/install-kits.sh" | cut -d' ' -f1)"

if [ "$(cat "$marker" 2>/dev/null)" != "$want" ]; then
  rm -f "$marker"
  if bash "$dir/install-kits.sh"; then
    echo "$want" > "$marker"
  else
    echo "install-kits.sh: some steps failed; will retry next session" >&2
  fi
fi
exit 0
