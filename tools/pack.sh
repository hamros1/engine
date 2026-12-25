#!/bin/bash
# Makes the folder for a friend with Windows, as one zip: tools/pack.sh COMMIT
# Everything is built from a clean copy of that commit. The list in "gather" is the only one of what goes in, and "inspect" refuses whatever is not on it.
# Never in it: keys, accounts, sessions, names of databases, the servers. It is approved by the user (25 December 2026).
set -eu

windows=$HOME/dlang/windows # what builds for Windows, with build-windows.sh in it: docs/audit/windows.md
libraries="0f3488da15cd28de30b914e3780cfe88ad7437d35face7230f28d64bbbb5d79c  libssl-3-x64.dll
fa99f04d726d79cdcd6a1aa62d0d249d91fe306028c5fc62a5600c452cae3056  libcrypto-3-x64.dll
ee6eafe8ab54fc1c864795a127dfe69f1fd12ed920033f75866c93884f2af6bb  libfreetype-6.dll" # as they were built from the sources named there
programs="studio.exe libssl-3-x64.dll libcrypto-3-x64.dll libfreetype-6.dll play.bat"
settings="content.txt address.txt auth/fingerprint.txt server/fingerprint.txt" # all that he gets of the folder local
leastDays=30                # so long the certificates must still be good

refuse() { echo "$1" >&2; exit 1; }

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
    # Not the rows for logging in, which only the server needs, nor the map that is only in the other set
    (cd "$copy" && find data -type f ! -path 'data/auth/*' ! -path 'data/maps/small_arena/*' -exec install -D -m 644 {} "$to/{}" \;)
}

# Looks at the finished folder as if somebody else had filled it. COPY is the clean copy.
inspect() { # COPY FOLDER
    local copy=$1 folder=$2 file odd me
    odd=$(find "$folder" ! -type f ! -type d)
    [ -z "$odd" ] || refuse "refused: no file and no folder: $odd"
    while IFS= read -r -d '' file; do
        file=${file#"$folder"/}
        case " $programs " in *" $file "*) continue ;; esac
        case " $settings " in *" ${file#local/} "*) [ "$file" = "${file#local/}" ] || continue ;; esac
        case $file in
        licences/CREDITS.md) continue ;;
        licences/*) [ ! -f "$copy/apps/studio/windows/$file" ] || continue ;;
        data/auth/*) ;;
        data/*) ! cmp -s "$copy/$file" "$folder/$file" || continue ;;
        esac
        refuse "refused: $file is not on the list"
    done < <(find "$folder" -type f -print0)
    for file in $programs; do [ -s "$folder/$file" ] || refuse "refused: $file is missing"; done
    for file in $settings; do [ -s "$folder/local/$file" ] || refuse "refused: local/$file is missing"; done
    for file in auth server; do
        [[ $(cat "$folder/local/$file/fingerprint.txt") =~ ^[0-9a-f]{64}$ ]] || refuse "refused: local/$file/fingerprint.txt holds something else than a fingerprint"
    done
    odd=$(grep -rlaE -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' "$folder" || true)
    [ -z "$odd" ] || refuse "refused: a private key is in $odd"
    # The name of this user and of the home folder, also as Windows writes text, with a zero behind each letter
    me=$(id -un)
    for file in "$me" "$HOME"; do
        odd=$(grep -rlaiF -e "$file" "$folder" || true)
        odd+=$(grep -rlaiP -e "$(sed 's/./\\Q&\\E\\x00/g' <<< "$file")" "$folder" || true)
        [ -z "$odd" ] || refuse "refused: the name of this computer's user or home folder is in $odd"
    done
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
bash "$windows/build-windows.sh" "$work/copy" "$work/built"
(cd "$work/built" && sha256sum --quiet --check <<< "$libraries") || refuse "a library is not the one that was looked at"
mkdir -p build
cp "$work/copy/studio.map" "$PWD/build/$name.map" # stays here: with it a crash on his side can be read
rm -rf "$work/copy"         # building leaves files in it
mkdir "$work/copy"
git archive "$commit" | tar -x -C "$work/copy"
gather "$work/copy" "$work/built" "$PWD/local" "$work/$name"
inspect "$work/copy" "$work/$name"
(cd "$work" && zip -q -X -r "$zip" "$name")
echo
echo "What is inside $zip:"
(cd "$work/$name" && find . -type f ! -path './data/*' -printf '%10s  %P\n' | sort -k 2)
echo "$(du -sb "$work/$name/data" | cut -f 1)  data, $(find "$work/$name/data" -type f | wc -l) files, all of them from the commit"
echo "Unpacked $(($(du -sb "$work/$name" | cut -f 1) / 1000000)) MB, packed $(($(stat -c %s "$zip") / 1000000)) MB. Nothing was sent to anybody."
