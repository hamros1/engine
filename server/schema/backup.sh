#!/bin/sh
# Copies the database of the server into a file, while it runs: backup.sh FILE
# Which database stands in local/server/database.txt. Restore it now and then: a copy that was never restored is a hope.
set -eu
[ $# = 1 ] || { echo "backup.sh FILE" >&2; exit 2; }
[ ! -e "$1" ] || { echo "$1 is there already" >&2; exit 1; }
setting=$(dirname "$0")/../../local/server/database.txt
[ -s "$setting" ] || { echo "local/server/database.txt is missing: it says which database" >&2; exit 1; }
trap 'rm -f "$1.part"' EXIT
pg_dump --format=custom --file="$1.part" --dbname="$(cat "$setting")"
mv "$1.part" "$1"
echo "saved in $1"
