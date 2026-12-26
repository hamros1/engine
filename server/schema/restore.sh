#!/bin/sh
# Makes a new database from one of the two files of backup.sh: restore.sh FILE NAME
# It is made beside the one that local/server/database.txt names, and never touches one that is there. To use it, write its name into that file, or for
# the accounts into local/auth/database.txt. Restore both of one copy, since each character belongs to the number of an account.
set -eu
[ $# = 2 ] || { echo "restore.sh FILE NAME" >&2; exit 2; }
[ -s "$1" ] || { echo "there is no file $1" >&2; exit 1; }
case $2 in *[!a-z0-9_]* | '') echo "a name has small letters, digits and _" >&2; exit 2 ;; esac
setting=$(dirname "$0")/../../local/server/database.txt
[ -s "$setting" ] || { echo "local/server/database.txt is missing: it says where databases are" >&2; exit 1; }
where=$(cat "$setting")
case $where in
*://*) echo "write local/server/database.txt as a name or as host=... dbname=..., not as an address" >&2; exit 2 ;;
*=*) target="$where dbname=$2" ;;
*) target="dbname=$2" ;;
esac
psql --quiet --no-psqlrc --set=ON_ERROR_STOP=1 --dbname="$where" --command="create database $2"
pg_restore --no-owner --exit-on-error --single-transaction --dbname="$target" "$1"
if [ -n "$(psql --no-psqlrc --tuples-only --no-align --dbname="$target" --command="select to_regclass('public.passwords')")" ]; then
    exec psql --no-psqlrc --dbname="$target" --command="select count(*) as accounts from accounts"
fi
psql --no-psqlrc --dbname="$target" --command="select (select count(*) from players) as accounts, (select count(*) from characters) as characters, (select count(*) from receipts) as receipts"
