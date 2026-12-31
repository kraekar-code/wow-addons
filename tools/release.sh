#!/usr/bin/env bash
# Packages one add-on folder with the BigWigs packager.
#   tools/release.sh ADDON OUT_DIR [packager options]
# PACKAGER is the path to the packager's release.sh. Pass -d to skip uploads.
# The packager expects one add-on per repository, so the folder is copied to a
# temporary repository tagged with the version of its TOC.
set -euo pipefail

addon=$1 out=$(realpath -m "$2"); shift 2
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^## Version: *\([^[:space:]]*\).*/\1/p' "$root/$addon/$addon.toc")
[ -n "$version" ] || { echo "No version in $addon.toc" >&2; exit 1; }

stage=$(mktemp -d); trap 'rm -rf "$stage"' EXIT
cp -r "$root/$addon/." "$stage"

# Only the notes of this version go to the sites.
notes="$stage/CHANGELOG.md"
awk -v v="$version" '/^## /{on = ($2 == v); next} on' "$root/changelogs/$addon.md" | sed '/./,$!d' > "$notes"
grep -q . "$notes" || { echo "No notes for $version in changelogs/$addon.md" >&2; exit 1; }
cat > "$stage/.pkgmeta" <<META
package-as: $addon
manual-changelog:
  filename: CHANGELOG.md
  markup-type: markdown
ignore:
  - CHANGELOG.md
META

git -C "$stage" init -q
git -C "$stage" add -A
git -C "$stage" -c user.name=release -c user.email=release@localhost commit -qm "$addon $version"
git -C "$stage" tag "$version"

mkdir -p "$out"
cp "$notes" "$out/$addon-$version.md"
# On GitHub, the packager refuses to build a tagged commit pushed to a branch,
# and ours always has a tag. It behaves the same without this variable.
env -u GITHUB_ACTIONS bash "$PACKAGER" -t "$stage" -r "$out" "$@"
[ -s "$out/$addon-$version.zip" ] || { echo "$addon-$version.zip was not built" >&2; exit 1; }
