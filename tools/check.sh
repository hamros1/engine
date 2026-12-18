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
