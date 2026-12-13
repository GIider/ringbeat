#!/usr/bin/env bash
# Takes the README screenshots of this checkout and, if any changed, force-pushes them as one parentless commit to the
# `screenshots` branch, so they never add to main's history. Run by the CI on every main commit (.cid.toml); see
# docs/RELEASING.md › Screenshots. Needs Playwright's Chromium and, for palette-optimised images, ImageMagick.
set -euo pipefail
cd "$(dirname "$0")/.."
shots=$(mktemp -d)
index=$(mktemp)
trap 'rm -rf "$shots" "$index"' EXIT

# Seed with the published shots, so unchanged ones keep their exact bytes.
old=$(git ls-remote origin refs/heads/screenshots | cut -f1)
if [ -n "$old" ]; then
  git fetch -q --no-tags --no-write-fetch-head origin "$old"
  git archive "$old" | tar -x -C "$shots"
fi

SCREENSHOT_DIR="$shots" npm run -s screenshots

# The shots as a tree in the object store, through a throwaway index (the checkout's own index is left alone).
rm -f "$index"
GIT_INDEX_FILE="$index" git --work-tree="$shots" add -A .
tree=$(GIT_INDEX_FILE="$index" git write-tree)
if [ -n "$old" ] && [ "$tree" = "$(git rev-parse "$old^{tree}")" ]; then
  echo "Screenshots unchanged."
  exit 0
fi
commit=$(git -c user.name=cid -c user.email=cid@localhost commit-tree "$tree" -m "Screenshots for $(git rev-parse HEAD)")
git -c core.hooksPath=/dev/null push -q --force-with-lease="refs/heads/screenshots:$old" origin "$commit:refs/heads/screenshots"
echo "Screenshots published: $commit"
