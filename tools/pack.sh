#!/bin/bash
# Makes the folder for a friend with Windows, as one zip: tools/pack.sh COMMIT
# Everything is built from a clean copy of that commit. The list in "gather" is the only one of what goes in, and "inspect" refuses whatever is not on it.
# Both databases are copied first, and without that copy there is no new version.
# Never in it: keys, accounts, sessions, names of databases, the servers. It is approved by the user (25 December 2026).
set -eu

windows=$HOME/dlang/windows # what builds for Windows, with build-windows.sh in it: docs/audit/windows.md
libraries="0f3488da15cd28de30b914e3780cfe88ad7437d35face7230f28d64bbbb5d79c  libssl-3-x64.dll
fa99f04d726d79cdcd6a1aa62d0d249d91fe306028c5fc62a5600c452cae3056  libcrypto-3-x64.dll
ee6eafe8ab54fc1c864795a127dfe69f1fd12ed920033f75866c93884f2af6bb  libfreetype-6.dll" # as they were built from the sources named there
programs="studio.exe libssl-3-x64.dll libcrypto-3-x64.dll libfreetype-6.dll play.bat"
settings="content.txt address.txt auth/fingerprint.txt server/fingerprint.txt" # all that he gets of the folder local
leastDays=30                # so long the certificates must still be good
mail='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}'
keyBeginnings="302e020100300506032b6570 302e020100300506032b656e 302e020100300506032b656f 308187020100301306072a8648ce3d0201 0201010420 300d06092a864886f70d0101010500048" # in hexadecimal numbers

refuse() { echo "$1" >&2; exit 1; }

# The tables and files of the game in a clean copy. Not the rows for logging in, which only the server needs, nor the map that is only in the other set
dataOf() { # COPY
    (cd "$1" && find data -type f ! -path 'data/auth/*' ! -path 'data/maps/small_arena/*')
}

# The folder TO, from the clean copy COPY, what was built in BUILT, and the folder local in LOCAL.
gather() { # COPY BUILT LOCAL TO
    local copy=$1 built=$2 local=$3 to file
    to=$(realpath -m "$4")
    mkdir -p "$to/local/auth" "$to/local/server" "$to/licences"
    for file in $programs; do install -m 644 "$built/$file" "$to/$file"; done
    for file in "$copy"/apps/studio/windows/licences/*.txt; do install -m 644 "$file" "$to/licences/"; done
    install -m 644 "$copy/assets/CREDITS.md" "$to/licences/CREDITS.md"
    echo free > "$to/local/content.txt"
    for file in $settings; do
        [ "$file" = content.txt ] || install -m 644 "$local/$file" "$to/local/$file"
    done
    while IFS= read -r file; do install -D -m 644 "$copy/$file" "$to/$file"; done < <(dataOf "$copy")
}

# What nobody else may ever see of this computer, as hexadecimal numbers, one in each line. Only for a pipe: it is never shown, and no program gets it as an argument.
secrets() { # LOCAL
    local local=$1 file line
    {
        for file in "$local"/auth/key.pem "$local"/server/key.pem; do
            [ ! -e "$file" ] || grep -v -e '-----' "$file" || return 1
        done
        for file in "$local"/auth/ticket.key "$local"/session*.txt; do [ ! -e "$file" ] || { cat "$file" && echo; } || return 1; done
        for file in "$local"/auth/database.txt "$local"/server/database.txt; do
            [ ! -e "$file" ] || sed -nE "s/.*password *= *'?([^' ]{6,}).*/\1/p; s|.*://[^:/@]*:([^@]{6,})@.*|\1|p; /[=@]/p" "$file" && echo
        done
        file=${PGPASSFILE:-$HOME/.pgpass}
        [ ! -r "$file" ] || cut -d : -f 5- "$file"
        echo
        echo "${PGPASSWORD:-}"
        git config user.email || true
        grep -ahoE "$mail" "$local"/auth/mail/* 2> /dev/null || true
    } | sort -u | while IFS= read -r line; do
        [ ${#line} -ge 6 ] || continue
        line=$(printf %s "$line" | xxd -p | tr -d '\n')
        printf '%s\n' "$line" "$(sed 's/../&00/g' <<< "$line")"       # and as Windows writes text
    done || return 1
    # Keys also as the bare numbers that they are
    [ ! -e "$local/auth/ticket.key" ] || tr -d ' \n' < "$local/auth/ticket.key" | tr A-F a-f
    echo
    for file in "$local"/auth/key.pem "$local"/server/key.pem; do
        [ -e "$file" ] || continue
        line=$(openssl pkey -in "$file" -noout -text | sed -n '/^priv:/,/^pub:/p' | grep '^ ' | tr -d ' :\n')
        [ ${#line} -ge 60 ] || return 1
        echo "$line"
    done
}

# Looks at the finished folder as if somebody else had filled it. COPY is the clean copy, LOCAL what checkLocal has looked at.
inspect() { # COPY FOLDER LOCAL
    local copy=$1 folder=$2 local=$3 file odd me hidden name one known there
    export LC_ALL=C             # bytes, whatever they are
    odd=$(find "$folder" ! -type f ! -type d)
    [ -z "$odd" ] || refuse "refused: no file and no folder: $odd"
    odd=$(find "$folder" -type d -empty)
    [ -z "$odd" ] || refuse "refused: an empty folder: $odd"
    known=$(grep -oE '[A-Za-z0-9_*-]+\.(mesh|rgba|ttf|wav|json)' "$copy/assets/CREDITS.md" || true
        sed -n 's/^look = \(.*\)/\1.mesh/p' "$copy/data/free/people.txt" 2> /dev/null || true) # the people, whom the credits name together
    while IFS= read -r -d '' file; do
        file=${file#"$folder"/}
        case $file in
        studio.exe) continue ;;     # new each time: what is in it is looked for below
        *.dll) ! (cd "$folder" && grep -F "  $file" <<< "$libraries" | sha256sum --status --check 2> /dev/null) || continue ;;
        play.bat) ! cmp -s "$copy/apps/studio/windows/$file" "$folder/$file" || continue ;;
        local/content.txt) [ "$(cat "$folder/$file")" != free ] || continue ;;
        local/address.txt) ! cmp -s "$local/address.txt" "$folder/$file" || continue ;;
        local/auth/fingerprint.txt | local/server/fingerprint.txt)
            [[ $(cat "$folder/$file") =~ ^[0-9a-f]{64}$ ]] || refuse "refused: $file holds something else than a fingerprint"
            [ "$(openssl x509 -in "$local/$(dirname "${file#local/}")/certificate.pem" -outform der 2> /dev/null | sha256sum | cut -d ' ' -f 1)" != "$(cat "$folder/$file")" ] || continue
            refuse "refused: $file is not the fingerprint of the certificate here" ;;
        licences/CREDITS.md) ! cmp -s "$copy/assets/CREDITS.md" "$folder/$file" || continue ;;
        licences/*) ! cmp -s "$copy/apps/studio/windows/$file" "$folder/$file" || continue ;;
        data/auth/*) ;;
        data/*.txt | data/*.mesh | data/*.rgba | data/*.ttf | data/*.wav | data/*.json)
            if cmp -s "$copy/$file" "$folder/$file"; then
                # the beginnings of WoW's files, whatever they are called
                case $(head -c 4 "$folder/$file" | tr -d '\0') in
                BLP[0-9] | MD2[0-9] | WDB[0-9C] | WCH[0-9] | REVM | SKIN | MPQ* | OggS | ID3*) refuse "refused: $file is a file of WoW or of another kind than its name says" ;;
                esac
                [[ $file != *.txt ]] || continue
                name=${file##*/}
                while IFS= read -r one; do [[ $name != $one ]] || continue 2; done <<< "$known"
                refuse "refused: $file is not named in assets/CREDITS.md"
            fi ;;
        esac
        refuse "refused: $file is not on the list, or it is not what the list says"
    done < <(find "$folder" -type f -print0)
    for file in $programs; do [ -s "$folder/$file" ] || refuse "refused: $file is missing"; done
    for file in $settings; do [ -s "$folder/local/$file" ] || refuse "refused: local/$file is missing"; done
    there=$(dataOf "$copy") && [ -n "$there" ] || refuse "refused: the clean copy holds no data of the game"
    while IFS= read -r file; do [ -f "$folder/$file" ] || refuse "refused: $file is missing"; done <<< "$there"

    # What no file may hold. The libraries and the licences are known letter by letter, and hold other people's addresses.
    odd=$(grep -rlaE -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' "$folder" || true)
    [ -z "$odd" ] || refuse "refused: a private key is in $odd"
    odd=$(grep -rlaE --exclude='*.dll' --exclude-dir=licences -e "$mail" "$folder" || true)
    odd+=$(grep -rlaP --exclude='*.dll' --exclude-dir=licences -e '(?:[A-Za-z0-9._%+-]\x00)+@\x00(?:[A-Za-z0-9-]\x00)+\.\x00(?:[A-Za-z]\x00){2}' "$folder" || true)
    [ -z "$odd" ] || refuse "refused: a mail address is in $odd"
    odd=$(grep -rlaiE -e '(dbname|password|passwd) *= *[^ ]|postgres(ql)?://' "$folder" || true)
    [ -z "$odd" ] || refuse "refused: what looks like the way to a database is in $odd"
    # The name of this user and of the home folder, also as Windows writes text, with a zero behind each letter
    me=$(id -un)
    for file in "$me" "$HOME"; do
        odd=$(grep -rlaiF -e "$file" "$folder" || true)
        odd+=$(grep -rlaiP -e "$(sed 's/./\\Q&\\E\\x00/g' <<< "$file")" "$folder" || true)
        [ -z "$odd" ] || refuse "refused: the name of this computer's user or home folder is in $odd"
    done
    # Private keys as bare numbers: first how one of any kind begins (Ed25519, elliptic curves, RSA), then those of this computer and its other secrets
    hidden=$(set -o pipefail; secrets "$local") || refuse "refused: the secrets of this computer cannot be read, so nobody can say whether they are in it"
    while IFS= read -r -d '' file; do
        case $file in *.dll) odd= ;; *) odd=$keyBeginnings ;; esac
        ! xxd -p "$file" | tr -d '\n' | grep -qF -f <(printf '%s\n' $odd $hidden) || refuse "refused: a secret of this computer, or a private key, is in $file"
    done < <(find "$folder" -type f -print0)
}

# The address by the function that the game itself uses, and two certificates that last and fit their fingerprints.
checkLocal() { # COPY LOCAL WORK
    local copy=$1 local=$2 work=$3 of address
    [ -s "$local/address.txt" ] || refuse "local/address.txt is missing: without it his game would look for the server on his own computer"
    echo 'import engine.platform.address, std.stdio; int main(string[] a) { try write(serverAddress(a[1])); catch (Exception e) { stderr.writeln(e.msg); return 1; } return 0; }' > "$work/address.d"
    dmd -i -I"$copy/platform/source" -I"$copy/core/source" -od"$work" -of"$work/address" "$work/address.d"
    address=$("$work/address" "$local/..") || exit 1
    [ "$address" != 127.0.0.1 ] || refuse "local/address.txt names this computer only, and his game would look for the server on his own"
    for of in auth server; do
        openssl x509 -in "$local/$of/certificate.pem" -noout -checkend $((leastDays * 86400)) > /dev/null ||
            refuse "The certificate in local/$of ends in less than $leastDays days, and then his game would refuse the server. Stop both servers, delete certificate.pem and key.pem in local/auth and local/server (not ticket.key), start both again, and run this again."
        [ "$(openssl x509 -in "$local/$of/certificate.pem" -outform der | sha256sum | cut -d ' ' -f 1)" = "$(cat "$local/$of/fingerprint.txt")" ] ||
            refuse "local/$of/fingerprint.txt does not belong to the certificate beside it: start the server once"
        echo "The certificate of $of is good until $(openssl x509 -in "$local/$of/certificate.pem" -noout -enddate | cut -d = -f 2)"
    done
}

# Nothing below when a test reads this file for what stands above.
[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

cd "$(dirname "$0")/.."
[ $# = 1 ] || { echo "tools/pack.sh COMMIT" >&2; exit 2; }
commit=$(git rev-parse --verify --quiet "$1^{commit}") || refuse "there is no commit $1"
[ -f "$windows/build-windows.sh" ] || refuse "$windows/build-windows.sh is missing: it builds the game for Windows, see docs/audit/windows.md"
name=game-${commit:0:8}
zip=$PWD/build/$name.zip
[ ! -e "$zip" ] || refuse "$zip is there already"
git merge-base --is-ancestor "$commit" main || echo "NOTE: $name is not in main. He should only get what is."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/copy"
git archive "$commit" | tar -x -C "$work/copy"
checkLocal "$work/copy" "$PWD/local" "$work"
server/schema/backup.sh "$PWD/local/copies/$(date +%Y-%m-%d-%H%M%S)-$name" || refuse "STOP HERE. Both databases must be copied before every new version. No package was made, and no new server may start before this works."
bash "$windows/build-windows.sh" "$work/copy" "$work/built"
mkdir -p build
cp "$work/copy/studio.map" "$PWD/build/$name.map" # stays here: with it a crash on his side can be read
rm -rf "$work/copy"         # building leaves files in it
mkdir "$work/copy"
git archive "$commit" | tar -x -C "$work/copy"
gather "$work/copy" "$work/built" "$PWD/local" "$work/$name"
inspect "$work/copy" "$work/$name" "$PWD/local"
(cd "$work" && zip -q -X -r "$zip" "$name")
echo
echo "What is inside $zip:"
(cd "$work/$name" && find . -type f ! -path './data/*' -printf '%10s  %P\n' | sort -k 2)
echo "$(du -sb "$work/$name/data" | cut -f 1)  data, $(find "$work/$name/data" -type f | wc -l) files, all of them from the commit"
echo "Unpacked $(($(du -sb "$work/$name" | cut -f 1) / 1000000)) MB, packed $(($(stat -c %s "$zip") / 1000000)) MB. Nothing was sent to anybody."
