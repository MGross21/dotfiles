#!/usr/bin/env bash
# Runs every bin/* of the relocated roots with --version; flags SIGKILL (bad signature) and dyld load failures.
set -uo pipefail
store=$1
ok=0 killed=0 dyld=0 timeout=0
while read -r root; do
  dir="$store/${root#/nix/store/}/bin"
  [ -d "$dir" ] || continue
  for b in "$dir"/*; do
    [ -f "$b" ] && [ -x "$b" ] || continue
    out=$(env -i HOME="$HOME" PATH=/usr/bin:/bin TERM=dumb perl -e 'alarm 5; exec @ARGV' "$b" --version </dev/null 2>&1)
    rc=$?
    if [ $rc -eq 137 ]; then
      killed=$((killed + 1)); echo "KILLED $b"
    elif grep -q -e 'Library not loaded' -e 'dyld' <<<"$out"; then
      dyld=$((dyld + 1)); echo "DYLD   $b: $(grep -m1 -e 'Library not loaded' -e dyld <<<"$out")"
    elif [ $rc -eq 142 ]; then
      timeout=$((timeout + 1))
    else
      ok=$((ok + 1))
    fi
  done
done <"$store/.roots"
echo "binaries: ran=$ok killed=$killed dyld=$dyld timeout=$timeout"
[ $killed -eq 0 ] && [ $dyld -eq 0 ]
