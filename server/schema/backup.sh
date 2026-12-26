#!/bin/sh
# Copies both databases into two files, while the servers run or not: backup.sh FILE
# FILE is that of the game server, and FILE.auth the accounts. The folder is made. Which databases stands in local/server/database.txt and local/auth/database.txt.
# Only you can read the copies: they hold addresses of mail and hashes of passwords. Restore one now and then: a copy that was never restored is a hope.
# Whoever calls it before a new version stops when it fails: tools/pack.sh and tools/play.sh do.
set -eu
[ $# = 1 ] || { echo "backup.sh FILE" >&2; exit 2; }
umask 077
local=$(dirname "$0")/../../local
trap 'code=$?; rm -f "$1.part" "$1.auth.part"; [ $code = 0 ] || echo "NOTHING WAS COPIED. Start no new version now." >&2; exit $code' EXIT
for file in "$1" "$1.auth"; do
    [ ! -e "$file" ] || { echo "$file is there already" >&2; exit 1; }
done
for of in server auth; do
    [ -s "$local/$of/database.txt" ] || { echo "local/$of/database.txt is missing: it says which database" >&2; exit 1; }
done
mkdir -p "$(dirname "$1")"
pg_dump --format=custom --file="$1.part" --dbname="$(cat "$local/server/database.txt")"
pg_dump --format=custom --file="$1.auth.part" --dbname="$(cat "$local/auth/database.txt")"
# read again, to the end
for file in "$1.part" "$1.auth.part"; do pg_restore --file=/dev/null "$file"; done
mv "$1.auth.part" "$1.auth"
mv "$1.part" "$1"
echo "saved in $1 and $1.auth"
