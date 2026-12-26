#!/bin/bash
# Starts the login server, the game server and the game, and stops the two servers when the game is closed.
# Where the servers can be reached stands in local/address.txt, which each of the three reads and checks itself. Without it: from this computer only.
# What stands behind it goes to the game: tools/play.sh --loss. Servers of this folder that run already at that address are used, and go on running.
# Servers that were built anew change the databases when they start. So both are copied before, into local/copies, and without a copy nothing starts.
# The game server gets a larger share of the processor than other programs, so that no fight waits for them.
set -u
cd "$(dirname "$0")/.."

for program in auth server studio; do
    [ -x "apps/$program/$program" ] || { echo "apps/$program is not built yet. In that folder: dub --skip-registry=all build --build=release"; exit 1; }
done
mkdir -p local/play
address=127.0.0.1
[ ! -e local/address.txt ] || address=$(tr -d ' \r\n' < local/address.txt) # a wrong one is refused by the servers, with the reason
started=()
stop() {
    [ ${#started[@]} -eq 0 ] || { kill "${started[@]}"; wait "${started[@]}"; } 2> /dev/null
}
trap stop EXIT
trap 'exit 1' INT TERM HUP

listeners() { ss -Hltn "sport = :$1" | awk '{ print $4 }'; } # at whichever address

# Whether the server of this folder answers at our address: the certificate is the one whose fingerprint the game knows.
isOurs() { # its name, its port, its protocol
    [ "$(timeout 5 openssl s_client -connect "$address:$2" -alpn "$3" < /dev/null 2> /dev/null | openssl x509 -outform der 2> /dev/null | sha256sum | cut -d ' ' -f 1)" = "$(cat "local/$1/fingerprint.txt" 2> /dev/null)" ]
}

runs() { # its name, its port, its protocol. Leaves when something else has the port
    local at what=game
    [ "$1" != auth ] || what=login
    at=$(listeners "$2")
    [ -n "$at" ] || return 1
    if ! grep -qxF "$address:$2" <<< "$at"; then
        echo "A program listens at $(echo $at), and not at $address:$2, where this game would look for the $what server. End that program, or correct local/address.txt."
        exit 1
    fi
    isOurs "$1" "$2" "$3" && return
    echo "What listens at $address:$2 is not the $what server of this folder, or it does not answer. End that program first."
    exit 1
}

serve() { # its name, its port, its protocol, and the command
    local name=$1 port=$2 protocol=$3
    shift 3
    runs "$name" "$port" "$protocol" && return
    local share=()
    if [ "$name" = server ]; then
        # 10000 is the largest share that systemd knows, and 100 is what everybody has. It needs no rights of an administrator, and the process number stays the server's
        share=(systemd-run --user --scope -q -p CPUWeight=10000)
        timeout 5 "${share[@]}" true > /dev/null 2>&1 || { share=(); echo "This computer cannot give the game server a larger share of the processor, so it gets the same as every other program."; }
    fi
    "${share[@]}" "$@" > "local/play/$name.txt" 2>&1 &
    local process=$!
    started+=("$process")
    for _ in {1..100}; do
        [ -z "$(listeners "$port")" ] || { runs "$name" "$port" "$protocol"; return; }
        kill -0 "$process" 2> /dev/null || break
        sleep 0.1
    done
    echo "$name did not start:"
    cat "local/play/$name.txt"
    exit 1
}

# local/copies/programs.txt: with which servers the databases were used last
now=$(sha256sum apps/auth/auth apps/server/server)
if [ "$now" != "$(cat local/copies/programs.txt 2> /dev/null)" ] && ! { runs auth 7401 engine-auth/1 && runs server 7400 engine-gate/1; }; then
    server/schema/backup.sh "local/copies/$(date +%Y-%m-%d-%H%M%S)" || { echo "Both databases must be copied before new servers start. Nothing was started."; exit 1; }
    echo "$now" > local/copies/programs.txt
fi

serve auth 7401 engine-auth/1 apps/auth/auth
serve server 7400 engine-gate/1 apps/server/server --all
echo "The code for a new account is in the newest file in local/auth/mail. What the servers say is in local/play."
apps/studio/studio online "$@"
