#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 [--major | --minor | --patch]" >&2
  exit 1
fi

BUMP_TYPE="$1"
case "$BUMP_TYPE" in
  --major|--minor|--patch) ;;
  *)
    echo "Error: Unknown argument '$BUMP_TYPE'. Expected --major, --minor, or --patch." >&2
    exit 1
    ;;
esac

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [ "$CURRENT_BRANCH" != "main" ]; then
  echo "Error: Must be on 'main' branch to bump version (currently on '$CURRENT_BRANCH')." >&2
  exit 1
fi

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Error: Working tree has uncommitted changes. Please commit or stash them first." >&2
  exit 1
fi

CURRENT_VERSION="$(sed -n 's/^version = "\([0-9]*\.[0-9]*\.[0-9]*\)"/\1/p' Cargo.toml | head -n 1)"
if [ -z "$CURRENT_VERSION" ]; then
  echo "Error: Could not parse current version from Cargo.toml" >&2
  exit 1
fi

IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT_VERSION"

case "$BUMP_TYPE" in
  --major)
    MAJOR=$((MAJOR + 1))
    MINOR=0
    PATCH=0
    ;;
  --minor)
    MINOR=$((MINOR + 1))
    PATCH=0
    ;;
  --patch)
    PATCH=$((PATCH + 1))
    ;;
esac

NEW_VERSION="${MAJOR}.${MINOR}.${PATCH}"
TAG="v${NEW_VERSION}"

if git rev-parse "$TAG" >/dev/null 2>&1; then
  echo "Error: Tag '$TAG' already exists." >&2
  exit 1
fi

echo "Bumping version: ${CURRENT_VERSION} -> ${NEW_VERSION} (${TAG})"

# Update Cargo.toml
perl -i -pe "if (\$. <= 10) { s/^version = \"\Q${CURRENT_VERSION}\E\"/version = \"${NEW_VERSION}\"/ }" Cargo.toml

# Update Cargo.lock for kart-rs package version
perl -0777 -i -pe "s/(name = \"kart-rs\"\nversion = \")\Q${CURRENT_VERSION}\E(\")/\${1}${NEW_VERSION}\${2}/" Cargo.lock

git add Cargo.toml Cargo.lock
git commit -m "chore: release ${TAG}"
git tag "$TAG"

echo "Pushing main and ${TAG} to origin..."
git push origin main "$TAG"
echo "Done! Released ${TAG}."
