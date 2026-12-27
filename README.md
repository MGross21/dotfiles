# Dotfiles & Installation

NixOS, nix-darwin and home-manager configurations. Option reference: [mgross21.github.io/dotfiles](https://mgross21.github.io/dotfiles/).

## Theme Catalog

<table>
  <thead>
    <tr>
      <th>Theme</th>
      <th>Login</th>
      <th>Desktop</th>
      <th>Applications</th>
      <th><a href="tv/README.md">TV</a></th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><b>Osaka Jade</b></td>
      <td><img src="Pictures/screenshots/version3_3/osaka-jade_login.png" width="180" alt="Osaka Jade login screen"/></td>
      <td><img src="Pictures/screenshots/version3_3/osaka-jade_desktop.png" width="180" alt="Osaka Jade desktop"/></td>
      <td><img src="Pictures/screenshots/version3_3/osaka-jade_apps.png" width="180" alt="Osaka Jade application themes"/></td>
      <td><img src="Pictures/screenshots/tv/osaka-jade_home.jpg" width="180" alt="Osaka Jade TV home screen"/></td>
    </tr>
    <tr>
      <td><b>Tokyo Night</b></td>
      <td><img src="Pictures/screenshots/version3_3/tokyo-night_login.png" width="180" alt="Tokyo Night login screen"/></td>
      <td><img src="Pictures/screenshots/version3_3/tokyo-night_desktop.png" width="180" alt="Tokyo Night desktop"/></td>
      <td><img src="Pictures/screenshots/version3_3/tokyo-night_apps.png" width="180" alt="Tokyo Night application themes"/></td>
      <td><img src="Pictures/screenshots/tv/tokyo-night_home.jpg" width="180" alt="Tokyo Night TV home screen"/></td>
    </tr>
    <tr>
      <td><b>Tomorrow Night Burns</b></td>
      <td><img src="Pictures/screenshots/version3_3/tomorrow-night-burns_login.png" width="180" alt="Tomorrow Night Burns login screen"/></td>
      <td><img src="Pictures/screenshots/version3_3/tomorrow-night-burns_desktop.png" width="180" alt="Tomorrow Night Burns desktop"/></td>
      <td><img src="Pictures/screenshots/version3_3/tomorrow-night-burns_apps.png" width="180" alt="Tomorrow Night Burns application themes"/></td>
      <td><img src="Pictures/screenshots/tv/tomorrow-night-burns_home.jpg" width="180" alt="Tomorrow Night Burns TV home screen"/></td>
    </tr>
  </tbody>
</table>

## System Info

| **Component**     | **Details**                                                          |        **Notes**            |
|-------------------|----------------------------------------------------------------------|-----------------------------|
| **Kernel**        | [Linux](https://github.com/torvalds/linux)                           |  Year of the Linux Desktop  |
| **Distribution**  | [NixOS](https://nixos.org)                                           |         *Nix btw*           |
| **Window Manager**| [Hyprland](https://wiki.hyprland.org)                                |    Tiling / Wayland         |
| **Desktop Shell** | [Quickshell](https://quickshell.org)                                 |  Bar, panels, notifications |
| **Launcher**      | [Vicinae](https://github.com/vicinaehq/vicinae)                      | Apps, files, clipboard      |
| **Graphics**      | [NVIDIA](https://wiki.archlinux.org/title/NVIDIA)                    |     Open Kernel Modules     |
| **Terminal**      | [Ghostty](https://github.com/mitchellh/ghostty)                  | Fast, GPU-accelerated       |
| **Shell**         | [Zsh](https://www.zsh.org)                                           |    Z-Shell (*"zish"*)       |
| **Font**          | [Ubuntu](https://design.ubuntu.com/font/)                            |         *sacrilegious*      |
| **System Theme**  | [adw-gtk3](https://github.com/lassekongo83/adw-gtk3)                 |  Colored from the palette   |
| **Icon Theme**    | [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) + [Kora](https://github.com/bikass/kora) | Folders match the theme |
| **Login Manager** | [Ly](https://codeberg.org/fairyglade/ly)                             | Default; [cosmic-greeter](https://github.com/pop-os/cosmic-greeter) optional |

## Hosts

| **Host**         | **System**                    |
|------------------|-------------------------------|
| `msi`            | NixOS laptop                  |
| `pc`             | NixOS desktop                 |
| `dell`           | NixOS server                  |
| `usb`            | Portable, encrypted NixOS     |
| `installer`      | Installer ISO                 |
| `mac`            | macOS with nix-darwin         |
| `mgross@wsl`     | WSL with home-manager         |

## NixOS Install (From Git)

For existing NixOS systems with flakes enabled:

```bash
git clone https://github.com/MGross21/dotfiles.git
cd dotfiles
sudo nixos-rebuild switch --flake .#msi
```

To stay on the latest nixos-unstable revisions:

```bash
nix flake update
sudo nixos-rebuild switch --flake .#msi
```

## New Machine

Boot the installer ISO, then from a working machine:

```bash
nix run github:nix-community/nixos-anywhere -- --flake .#<host> \
  --generate-hardware-config nixos-generate-config hosts/<host>/hardware-configuration.nix root@<ip>
```

Workstations, after first login:

```bash
git clone https://github.com/MGross21/dotfiles.git ~/dotfiles
```

Without a second machine, on the ISO:

```bash
disko-install --flake github:MGross21/dotfiles#<host> --disk main /dev/<disk>
```

## macOS (nix-darwin)

```bash
sh <(curl -L https://nixos.org/nix/install) --daemon
xcode-select --install
git clone https://github.com/MGross21/dotfiles.git ~/dotfiles
sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/master#darwin-rebuild -- switch --flake ~/dotfiles#mac
```

## WSL (terminal tooling)

```bash
sh <(curl -L https://nixos.org/nix/install) --daemon
git clone https://github.com/MGross21/dotfiles.git ~/dotfiles
nix --extra-experimental-features 'nix-command flakes' run home-manager/master -- switch --flake ~/dotfiles#mgross@wsl -b hm-bak
command -v zsh | sudo tee -a /etc/shells
chsh -s "$(command -v zsh)"
```
