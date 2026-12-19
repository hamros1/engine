#!/bin/sh
# Everything that must pass before a commit: the import rules, all tests, and release builds.
# Needs dmd and dub on PATH.
set -eu
cd "$(dirname "$0")/.."

dub="dub --skip-registry=all --vquiet"

cmp AGENTS.md CLAUDE.md    # the same rules for every agent

(cd tools/checkdeps && $dub test && $dub build)
tools/checkdeps/checkdeps .

for package in */dub.json apps/*/dub.json; do
    [ -e "$package" ] || continue
    directory=$(dirname "$package")
    echo "== $directory"
    (cd "$directory" && $dub test && $dub build --build=release)
done
echo "all checks passed"

# Whoever works here may not change what they are checked by without asking. Compared with what is on GitHub.
if git rev-parse --verify --quiet origin/main > /dev/null; then
    changed=$(git diff --name-only origin/main -- tools AGENTS.md CLAUDE.md docs/DESIGN.md; git ls-files --others --exclude-standard -- tools)
    [ -z "$changed" ] || printf 'THE USER MUST AGREE to the changes in:\n%s\n' "$changed"
fi
