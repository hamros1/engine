#!/bin/bash
# Starts the login server, the game server and the game, and stops the two servers when the game is closed.
# Where the servers can be reached stands in local/address.txt, which each of the three reads and checks itself. Without it: from this computer only.
# What stands behind it goes to the game: tools/play.sh --loss. Servers that run already are used, and go on running.
set -u
cd "$(dirname "$0")/.."

for program in auth server studio; do
    [ -x "apps/$program/$program" ] || { echo "apps/$program is not built yet. In that folder: dub --skip-registry=all build --build=release"; exit 1; }
done
mkdir -p local/play
started=()
stop() {
    [ ${#started[@]} -eq 0 ] || { kill "${started[@]}"; wait "${started[@]}"; } 2> /dev/null
}
trap stop EXIT
trap 'exit 1' INT TERM HUP

answers() { [ -n "$(ss -Hltn "sport = :$1")" ]; } # at whichever address it listens

serve() { # its name, its port, and the command
    local name=$1 port=$2
    shift 2
    answers "$port" && return
    "$@" > "local/play/$name.txt" 2>&1 &
    local process=$!
    started+=("$process")
    for _ in {1..100}; do
        answers "$port" && return
        kill -0 "$process" 2> /dev/null || break
        sleep 0.1
    done
    echo "$name did not start:"
    cat "local/play/$name.txt"
    exit 1
}

serve auth 7401 apps/auth/auth
serve server 7400 apps/server/server --all
echo "The code for a new account is in the newest file in local/auth/mail. What the servers say is in local/play."
apps/studio/studio online "$@"
