#!/bin/bash
# Publishes the version in VERSION:
#   1. checks everything is ready (clean trees, changelog entry, GitHub access, tag is new)
#   2. builds the universal zip (./build.sh --package)
#   3. tags vX.Y.Z, pushes it and creates the GitHub release with the zip, checksum and
#      the CHANGELOG.md entry as notes, then checks the uploaded zip's checksum
#   4. updates the Homebrew cask, raises the tap's patch version, and tags and releases the tap
#
#   ./release.sh            do it
#   ./release.sh --dry-run  run the checks and the build, show the notes and the cask
#                           change, but change nothing on GitHub or in either repo
#
# Before running: set VERSION, add a "## [X.Y.Z] - date" entry to CHANGELOG.md, commit.
# Needs: gh logged in with push access to both repos; the tap cloned next to this repo
# (or set TAP_DIR).
set -euo pipefail
cd "$(dirname "$0")"

APP_REPO="botikadar/claude-usage-widget"
TAP_REPO="botikadar/homebrew-tap"
CASK="claude-usage"
TAP_DIR="${TAP_DIR:-../homebrew-tap}"

DRY_RUN=false
[ "${1:-}" = "--dry-run" ] && DRY_RUN=true

VERSION="$(tr -d '[:space:]' < VERSION)"
TAG="v$VERSION"
ZIP="dist/ClaudeUsage-$VERSION-macOS.zip"
CASK_FILE="$TAP_DIR/Casks/$CASK.rb"

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
fail() { printf '\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }
warn() { printf '\033[33mWarning:\033[0m %s\n' "$*" >&2; }
# In a dry run, problems that only matter for publishing are warnings.
blocker() { if $DRY_RUN; then warn "$*"; else fail "$*"; fi; }

# Prints a CHANGELOG.md section's body, without its heading or surrounding blank lines.
changelog_section() {
  awk -v v="$2" '
    index($0, "## [" v "]") == 1 { on = 1; next }
    on && /^## \[/ { exit }
    on { print }
  ' "$1" | sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;ba' -e '}'
}

# ---- 1. Checks ---------------------------------------------------------------
step "Checking Claude Usage $VERSION is ready"

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "VERSION must look like 1.2.3, got '$VERSION'"
command -v gh >/dev/null || fail "GitHub CLI (gh) not found"
[ -f "$CASK_FILE" ] || fail "cask not found at $CASK_FILE (clone $TAP_REPO there, or set TAP_DIR)"

[ -z "$(git status --porcelain)" ] || blocker "this repo has uncommitted changes"
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ] || blocker "not on the main branch"
git fetch -q origin
[ "$(git rev-list --count HEAD..origin/main)" = "0" ] || blocker "main is behind origin/main; pull first"

if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || git ls-remote --exit-code --tags origin "$TAG" >/dev/null 2>&1; then
  blocker "tag $TAG already exists; raise VERSION first"
fi

NOTES_BODY="$(changelog_section CHANGELOG.md "$VERSION")"
[ -n "$NOTES_BODY" ] || fail "CHANGELOG.md has no '## [$VERSION]' entry"

for repo in "$APP_REPO" "$TAP_REPO"; do
  [ "$(gh api "repos/$repo" -q .permissions.push 2>/dev/null)" = "true" ] \
    || blocker "gh account '$(gh api user -q .login 2>/dev/null || echo '?')' cannot push to $repo; run: gh auth switch"
done

[ -z "$(git -C "$TAP_DIR" status --porcelain)" ] || blocker "the tap ($TAP_DIR) has uncommitted changes"
git -C "$TAP_DIR" fetch -q origin
[ "$(git -C "$TAP_DIR" rev-list --count HEAD..origin/main)" = "0" ] || blocker "the tap is behind origin/main; pull it first"

# ---- 2. Build -----------------------------------------------------------------
step "Building $ZIP"
./build.sh --package 2>&1 | grep -E '^(Compiling|Done|SHA-256)' || true
[ -f "$ZIP" ] || fail "build did not produce $ZIP"
SHA="$(cat "$ZIP.sha256")"

NOTES="$NOTES_BODY

## Install

**Homebrew**

\`\`\`sh
brew tap botikadar/tap
brew trust --cask botikadar/tap/$CASK
brew install --cask $CASK
\`\`\`

Already installed with Homebrew? Run \`brew upgrade --cask $CASK\`.

**Download:** unzip \`$(basename "$ZIP")\` and move **Claude Usage.app** to Applications. It runs on Apple silicon and Intel Macs with macOS 13 or later, and needs Claude Code installed and logged in.

The app isn't notarized, so macOS blocks the first launch: open **System Settings → Privacy & Security** and click **Open Anyway**. See the [README](https://github.com/$APP_REPO#install) for details.

**SHA-256** \`$SHA\`"

# Tap: new patch version and changelog entry.
TAP_VERSION_OLD="$(tr -d '[:space:]' < "$TAP_DIR/VERSION")"
IFS=. read -r MAJ MIN PAT <<< "$TAP_VERSION_OLD"
TAP_VERSION="$MAJ.$MIN.$((PAT + 1))"
TAP_TAG="v$TAP_VERSION"
TODAY="$(date +%Y-%m-%d)"
TAP_ENTRY="- Update \`$CASK\` to $VERSION ([release notes](https://github.com/$APP_REPO/releases/tag/$TAG))"

if $DRY_RUN; then
  step "Dry run: app release notes for $TAG"
  echo "$NOTES"
  step "Dry run: cask change"
  sed -E -e "s/^  version \".*\"/  version \"$VERSION\"/" -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$CASK_FILE" \
    | diff "$CASK_FILE" - || true
  step "Dry run: tap $TAP_VERSION_OLD → $TAP_VERSION, changelog entry:"
  echo "$TAP_ENTRY"
  printf '\nNothing was pushed or changed. Run ./release.sh to publish.\n'
  exit 0
fi

# ---- 3. App release -------------------------------------------------------------
step "Tagging and releasing $TAG"
git tag -a "$TAG" -m "Claude Usage $VERSION"
git push -q origin main
git push -q origin "$TAG"
gh release create "$TAG" "$ZIP" "$ZIP.sha256" --repo "$APP_REPO" \
  --title "Claude Usage $VERSION" --notes "$NOTES" --latest

step "Checking the uploaded zip"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
gh release download "$TAG" --repo "$APP_REPO" -p "$(basename "$ZIP")" -D "$CHECK_DIR"
[ "$(shasum -a 256 "$CHECK_DIR/$(basename "$ZIP")" | awk '{print $1}')" = "$SHA" ] \
  || fail "the uploaded zip's checksum does not match; the cask was NOT updated"
echo "Checksum matches."

# ---- 4. Homebrew tap ----------------------------------------------------------------
step "Updating the $CASK cask and releasing tap $TAP_TAG"
git -C "$TAP_DIR" pull -q --ff-only
sed -i '' -E -e "s/^  version \".*\"/  version \"$VERSION\"/" -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$CASK_FILE"
grep -q "version \"$VERSION\"" "$CASK_FILE" && grep -q "sha256 \"$SHA\"" "$CASK_FILE" \
  || fail "could not update $CASK_FILE"
if command -v brew >/dev/null; then
  brew style "$CASK_FILE" >/dev/null || fail "brew style found problems in $CASK_FILE"
fi

echo "$TAP_VERSION" > "$TAP_DIR/VERSION"
awk -v head="## [$TAP_VERSION] - $TODAY" -v entry="$TAP_ENTRY" '
  !done && /^## \[/ { print head; print ""; print entry; print ""; done = 1 }
  { print }
' "$TAP_DIR/CHANGELOG.md" > "$TAP_DIR/CHANGELOG.md.new" && mv "$TAP_DIR/CHANGELOG.md.new" "$TAP_DIR/CHANGELOG.md"

git -C "$TAP_DIR" add -A
git -C "$TAP_DIR" commit -q -m "Update $CASK to $VERSION ($TAP_VERSION)"
git -C "$TAP_DIR" tag -a "$TAP_TAG" -m "Tap $TAP_VERSION"
git -C "$TAP_DIR" push -q origin main
git -C "$TAP_DIR" push -q origin "$TAP_TAG"
gh release create "$TAP_TAG" --repo "$TAP_REPO" --title "Tap $TAP_VERSION" --latest --notes "$TAP_ENTRY

\`\`\`sh
brew upgrade --cask $CASK
\`\`\`"

step "Released"
echo "App:  https://github.com/$APP_REPO/releases/tag/$TAG"
echo "Tap:  https://github.com/$TAP_REPO/releases/tag/$TAP_TAG"
echo "Users get it with: brew update && brew upgrade --cask $CASK"
