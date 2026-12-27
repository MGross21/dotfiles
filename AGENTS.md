# AGENTS.md

NixOS, nix-darwin and home-manager dotfiles.

## Layout

- `modules/`: `nixos/`, `darwin/`, `system/` (NixOS and darwin), `home/` (portable home-manager), `shared/` (options for all).
- `hosts/`: NixOS `msi`, `pc`, `dell` (server), `usb`, `installer`; nix-darwin `mac`. Standalone home-manager: `<user>@wsl`.
- `parts/`: flake-parts outputs (apps, checks, docs, packages). `pkgs/`: local packages. `themes/`: palettes. `.config/`: app configs linked into home.

## Workflow

- Format Nix with `nixfmt`.
- Verify the touched attr with `nix eval`, plus `nix flake check --no-build`; `nix build .#docs` after option changes.
- Preview docs: `nix run .#docs-serve [port]`.
- TV: `tv/default.nix` declares it; `nix run .#tv -- apply|check|accept|restore` acts on it over ADB, with USB debugging on. It is found by mDNS; `TV_HOST` overrides. `nix build .#tvTest` tests it in an emulator; `nix run .#tv-previews` refreshes its README images.
- Commits: Conventional Commits `type(scope): summary`, lowercase, imperative, no trailing period.
- Markdown: one line per paragraph, no hard wrap. README is install/showcase only; maintainer commands go here.

## Modules

- Native options first (`powerManagement.*Commands`, `services.udev.extraRules`, module `settings`); custom units or text only when no option exists.
- Config files: attrsets rendered with `pkgs.formats.*`, `lib.generators.*` or `hm.generators.toHyprconf`; `''` text only where no generator fits (`extraConfig`-style options).
- Firewall ports, groups and hardware toggles live in the module of the feature that needs them, behind its enable flag.
- Prefer interpolating existing variables or config values over hardcoding literals they already define (hostnames, users, paths, ports, names). When a name must also satisfy a constraint like sort order, enforce it with a fixed prefix around the variable, not by hardcoding the value.
- Don't enable `system.etc.overlay`: it doesn't migrate existing `/etc` (SSH host keys, NetworkManager connections, shadow).

## Options

- Option and unit descriptions state only what the value is or does; no sentinel behavior, current-usage context, status tags, or usage hints.
- Note a sentinel's meaning as a short inline comment on the `default` line (`default = null; # unthemed`).
- `defaultText` when the default reads `config` or `pkgs`; `lib.literalExpression` for Nix, `lib.literalMD` for prose; `{option}` roles for cross-references; examples nixfmt-formatted.

## Scripts and binaries

- `pkgs.writeShellApplication`, not `writeShellScript`/`writeShellScriptBin`; bodies beyond a few lines live in a sibling `.sh` read with `builtins.readFile`.
- Dependencies go in `runtimeInputs`, called by bare name, with `inheritPath = false` unless the script runs caller-supplied commands or host tools (`/run/wrappers`, session binaries).
- Nix values reach scripts through `runtimeEnv` as UPPERCASE variables; for lists, build the command in Nix and pass its path.
- Outside script bodies (`ExecStart`, wrapper targets, config values), reference binaries with `lib.getExe`/`lib.getExe'`, never `${pkg}/bin/x`.
- Wrap binaries with `makeWrapper`/`wrapProgram`, not a shell script.
- Repo tooling is a flake `apps` entry in `parts/`, not a loose script.

## Nix language

- Quote URLs; no bare `https://…` literals.
- No `rec { }`; use `let … in` (`finalAttrs` for derivations).
- No file- or module-level `with`; `with` scoped to one expression (`with pkgs; [ … ]`) is fine.
- `//` replaces whole top-level keys; when nested keys must merge, use `lib.recursiveUpdate` or module merging.
- Local sources use `lib.fileset.toSource` or `builtins.path` with a fixed `name`, never bare `src = ./.`.

## Flake inputs

- No `<nixpkgs>` lookup paths; dependencies come from flake inputs.
- `import inputs.nixpkgs` always passes explicit `config` and `overlays`.
- Inputs pinned without `inputs.nixpkgs.follows` (`spotifast`, `openclaw`) are intentional; don't add `follows`.
