# TV

Debloats a Google TV over ADB and gives it a home screen themed from `themes/`. The TV is declared in `default.nix`, the home screen is `pkgs/tv-home`, and `scripts/tv.sh` applies both.

## Theme Catalog

<table>
  <thead>
    <tr>
      <th>Theme</th>
      <th>Home</th>
      <th>Apps</th>
      <th>System</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><b>Osaka Jade</b></td>
      <td><img src="../Pictures/screenshots/tv/osaka-jade_home.jpg" width="240" alt="Osaka Jade TV home page"/></td>
      <td><img src="../Pictures/screenshots/tv/osaka-jade_apps.jpg" width="240" alt="Osaka Jade TV apps page"/></td>
      <td><img src="../Pictures/screenshots/tv/osaka-jade_system.jpg" width="240" alt="Osaka Jade TV system page"/></td>
    </tr>
    <tr>
      <td><b>Tokyo Night</b></td>
      <td><img src="../Pictures/screenshots/tv/tokyo-night_home.jpg" width="240" alt="Tokyo Night TV home page"/></td>
      <td><img src="../Pictures/screenshots/tv/tokyo-night_apps.jpg" width="240" alt="Tokyo Night TV apps page"/></td>
      <td><img src="../Pictures/screenshots/tv/tokyo-night_system.jpg" width="240" alt="Tokyo Night TV system page"/></td>
    </tr>
    <tr>
      <td><b>Tomorrow Night Burns</b></td>
      <td><img src="../Pictures/screenshots/tv/tomorrow-night-burns_home.jpg" width="240" alt="Tomorrow Night Burns TV home page"/></td>
      <td><img src="../Pictures/screenshots/tv/tomorrow-night-burns_apps.jpg" width="240" alt="Tomorrow Night Burns TV apps page"/></td>
      <td><img src="../Pictures/screenshots/tv/tomorrow-night-burns_system.jpg" width="240" alt="Tomorrow Night Burns TV system page"/></td>
    </tr>
  </tbody>
</table>

## Use

Turn on USB debugging on the TV, then:

| Command | Does |
|---|---|
| `nix run .#tv -- apply` | Makes the TV match `default.nix` |
| `nix run .#tv -- check` | Reports drift, including system apps added by a firmware update |
| `nix run .#tv -- accept` | Marks the current system apps as known |
| `nix run .#tv -- restore` | Brings back the stock home, disabled apps and saved apps |

The TV is found by mDNS and matched on `product`. Set `TV_HOST` to skip discovery.

- **User apps** are an allowlist: anything not in `launcher.apps` is uninstalled, after its installer is saved. Logins are lost.
- **System apps** are a denylist. An allowlist could disable a driver or boot component added by a firmware update.
- **`takeHome`** replaces Google's home screen. It refuses while the setup wizard owns a saved Wi-Fi network, because disabling the wizard deletes that network.
- **`launcher.keys`** maps remote buttons to apps. An accessibility service catches them, because Android sends some, such as YouTube, only to the stock home. It sees key presses, not screen contents.
- **`clockScreensaver`** replaces the current screensaver with a clock in the home screen's theme.
- **State**, including the launcher's signing key and saved installers, lives in `~/.local/state/tcl-tv`.

## Test

`nix build .#tvTest` boots an Android TV emulator, installs stand-in apps, runs `apply`, `check` and `restore` on it, and photographs every page in every theme. It needs KVM. `nix run .#tv-previews` runs it and copies the images above into the repo.

Icons are from [Arcticons](https://github.com/Arcticons-Team/Arcticons).
