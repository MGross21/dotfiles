#!/usr/bin/env bash
# Usage: relocate.sh <dest-store> <store-path>...  (dest must be same length as /nix/store)
set -euo pipefail
dest=$1; shift
[ ${#dest} -eq 10 ] || { echo "dest must be 10 chars" >&2; exit 1; }
mkdir -p "$dest"

closure=$(nix-store -qR "$@")
for p in $closure; do
  d="$dest/${p#/nix/store/}"
  [ -e "$d" ] && continue
  cp -a "$p" "$dest/"
  chmod -R u+w "$d"
done

patched=0 signed=0
while IFS= read -r -d '' f; do
  LC_ALL=C perl -0777 -pi -e "s|/nix/store|$dest|g" "$f"
  patched=$((patched + 1))
  if file -b "$f" | grep -q Mach-O; then
    codesign -f -s - --preserve-metadata=entitlements,requirements,flags,runtime "$f" 2>/dev/null \
      || codesign -f -s - "$f"
    signed=$((signed + 1))
  fi
done < <(grep -rla --null /nix/store "$dest")

while IFS= read -r -d '' l; do
  t=$(readlink "$l")
  case $t in /nix/store*) ln -sfn "$dest${t#/nix/store}" "$l" ;; esac
done < <(find "$dest" -type l -print0)

echo "paths=$(echo "$closure" | wc -l | tr -d ' ') patched=$patched resigned=$signed leftover=$(grep -rla /nix/store "$dest" | wc -l | tr -d ' ')"
