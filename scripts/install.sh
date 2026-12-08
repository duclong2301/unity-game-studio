#!/usr/bin/env bash
# Install the Unity Game Studio kit into a Unity project.
#
# Usage:
#   scripts/install.sh <path-to-unity-project> [--force]
#
# By default existing files in the target are never overwritten (merge mode),
# so it is safe to run on a project that already has a .claude/ folder.
# --force overwrites kit files that already exist in the target.
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-}"
FORCE="${2:-}"

if [ -z "$TARGET" ] || [ ! -d "$TARGET" ]; then
  echo "usage: scripts/install.sh <path-to-unity-project> [--force]" >&2
  exit 1
fi
TARGET="$(cd "$TARGET" && pwd)"

if [ ! -d "$TARGET/Assets" ] || [ ! -d "$TARGET/ProjectSettings" ]; then
  echo "warning: $TARGET has no Assets/ + ProjectSettings/ — is it a Unity project? continuing anyway" >&2
fi

if [ "$FORCE" = "--force" ]; then
  RSYNC_MODE=()
  echo "Installing into $TARGET (overwrite mode)"
else
  RSYNC_MODE=(--ignore-existing)
  echo "Installing into $TARGET (merge mode: existing files are kept)"
fi

mkdir -p "$TARGET/.claude"
rsync -a "${RSYNC_MODE[@]}" --exclude 'settings.local.json' "$KIT_ROOT/.claude/" "$TARGET/.claude/"
chmod +x "$TARGET"/.claude/hooks/*.sh 2>/dev/null || true

if [ ! -f "$TARGET/CLAUDE.md" ]; then
  cp "$KIT_ROOT/templates/CLAUDE.md" "$TARGET/CLAUDE.md"
  echo "  + CLAUDE.md (from templates/CLAUDE.md — fill in the Technology Stack)"
else
  echo "  = CLAUDE.md already exists — compare it with templates/CLAUDE.md and merge by hand"
fi

# Studio working folders the skills and hooks expect.
for d in design/gdd docs/architecture production/sprints production/milestones \
         production/session-state production/session-logs tests/EditMode tests/PlayMode prototypes; do
  mkdir -p "$TARGET/$d"
done

# Keep personal and generated files out of git.
GITIGNORE="$TARGET/.gitignore"
touch "$GITIGNORE"
for entry in ".claude/settings.local.json" "CLAUDE.local.md" "production/session-logs/" "production/session-state/"; do
  grep -qxF "$entry" "$GITIGNORE" || echo "$entry" >> "$GITIGNORE"
done

echo "Done. Open the project in Claude Code and run /start."
