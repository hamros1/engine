#!/bin/sh
# Everything that must pass before a commit: the import rules, all tests, and release builds.
# Needs dmd and dub on PATH.
set -eu
cd "$(dirname "$0")/.."

dub="dub --skip-registry=all --vquiet"

cmp AGENTS.md CLAUDE.md    # the same rules for every agent

(cd tools/checkdeps && $dub test && $dub build)
tools/checkdeps/checkdeps .

# All packages at once. dub copies every library it builds into that library's folder, so two of them in one folder
# disturb each other. Each package therefore builds in a folder of links of its own, with its own build cache.
# What each one says is shown at the end. One failure fails the whole check.
packages=$(for file in */dub.json apps/*/dub.json; do dirname "$file"; done)
work=${XDG_CACHE_HOME:-$HOME/.cache}/engine-check$PWD
here=$PWD

links() { # the folder to fill
    rm -rf "$1" && mkdir -p "$1/apps"
    for entry in *; do
        [ "$entry" = apps ] || [ -e "$entry/dub.json" ] || ln -s "$here/$entry" "$1/$entry"
    done
    for each in $packages; do
        mkdir "$1/$each"
        for entry in "$each"/*; do # the folders and dub.json, not what was built there
            [ ! -d "$entry" ] && [ "$entry" != "$each/dub.json" ] || ln -s "$here/$entry" "$1/$entry"
        done
    done
}

check() { # one package
    export DUB_HOME="$work/$1/cache"
    links "$work/$1/tree" && cd "$work/$1/tree/$1" && $dub test && $dub build --build=release && touch "$work/$1/passed"
}

for package in $packages; do
    mkdir -p "$work/$package"
    rm -f "$work/$package/passed"
    (check "$package") > "$work/$package/said" 2>&1 &
done
wait
failed=
for package in $packages; do
    echo "== $package"
    cat "$work/$package/said"
    [ -e "$work/$package/passed" ] || failed="$failed $package"
done
[ -z "$failed" ] || { echo "FAILED:$failed"; exit 1; }
echo "all checks passed"

# Whoever works here may not change what they are checked by without asking. Compared with what is on GitHub.
if git rev-parse --verify --quiet origin/main > /dev/null; then
    changed=$(git diff --name-only origin/main -- tools AGENTS.md CLAUDE.md docs/DESIGN.md; git ls-files --others --exclude-standard -- tools)
    [ -z "$changed" ] || printf 'THE USER MUST AGREE to the changes in:\n%s\n' "$changed"
fi
