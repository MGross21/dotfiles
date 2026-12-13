#!/usr/bin/env bash
# Runs relocated binaries with /nix gone; prints PASS/FAIL per check.
set -uo pipefail
store=$1
bin() { echo "$store/$(basename "$(grep -E -- "-$1-[0-9][^-]*$" "$store/.roots" | head -1)")/bin/$2"; }
fail=0
check() {
  local name=$1; shift
  if out=$(env -i HOME="$HOME" PATH=/usr/bin:/bin TERM=dumb SSL_CERT_FILE=/etc/ssl/cert.pem NIX_SSL_CERT_FILE=/etc/ssl/cert.pem "$@" 2>&1); then
    echo "PASS $name: $(echo "$out" | head -1)"
  else
    echo "FAIL $name (exit $?): $(echo "$out" | tail -3)"; fail=1
  fi
}

[ -e /nix/store ] && { echo "FAIL /nix/store still exists"; fail=1; } || echo "PASS /nix/store absent"

check git        "$(bin git git)" --version
check git-clone  "$(bin git git)" clone -q --depth 1 https://github.com/nix-community/nixago "$(mktemp -d)/c"
check python-ssl "$(bin python3 python3)" -c 'import ssl,sqlite3,ctypes,decimal;print(ssl.OPENSSL_VERSION)'
check ripgrep    "$(bin ripgrep rg)" --version
check bat        "$(bin bat bat)" --version
check neovim     "$(bin neovim nvim)" --headless '+lua io.write(vim.version().major.."."..vim.version().minor)' +qa
check starship   "$(bin starship starship)" --version
check zsh        "$(bin zsh zsh)" -c 'zmodload zsh/zutil && echo ok'
check nix-eval   "$(bin nix nix)" --extra-experimental-features 'nix-command flakes' eval \
  --store 'dummy://?read-only=false&store=/nix/store' --raw 'github:NixOS/nixpkgs/nixpkgs-unstable#ripgrep.outPath'

echo "codesign spot check:"; codesign -dv "$(bin ripgrep rg)" 2>&1 | grep -E 'Signature|flags'
exit $fail
