# Design

How the package turns Azeron's Linux AppImage into a Nix package. Everything
described here is in [package.nix](../package.nix) and
[scripts/update.sh](../scripts/update.sh).

## Azeron's own Electron

The app is an Electron app whose main process ships as V8 bytecode,
`out/main/main-process.jsc` inside `resources/app.asar`. V8 accepts bytecode
only from the same V8 build, so the app runs on the Electron binary it was
compiled for and on no other, including the Electron in nixpkgs. The package
therefore keeps Azeron's Electron and its files as shipped. The same binding
is why there is no aarch64 package: Azeron's Linux build is x86_64 only.

## Libraries

`autoPatchelfHook` resolves every library the binaries and native modules
name from nixpkgs when the package builds, and a library it cannot find
fails the build with its name. FFmpeg, ANGLE and SwiftShader, which Electron
ships beside itself, stay Azeron's. The Vulkan loader is replaced by
nixpkgs', as nixpkgs does for its own Electron.

Electron opens much of what it uses by name at runtime instead of linking
it: libglvnd's `libEGL.so.1` for ANGLE, `libpci` to identify the GPU,
`libnotify` for the app's profile-switch notifications, PulseAudio,
libsecret, GTK and more; the app's `koffi` module opens `libsystemd.so.0`
for KDE Wayland window tracking. A runtime open searches the run path of
the file that calls it, not the executable's, so the run path of every
patched file carries the library set nixpkgs gives its own Electron
binary. Without libglvnd the GPU process exits at start, the window never
receives a frame, and the compositor never shows it; only the tray icon
appears. The wrapper carries GTK's settings schemas through
`wrapGAppsHook3`, as nixpkgs' Electron wrapper does.

## What is left out of the AppImage

- `AppRun`, `.DirIcon`, the icon link and the desktop file: the AppImage's
  own launcher. The package installs its own desktop entry, because
  Azeron's spells `StartupWMClass` out as one numbered key per letter.
- `usr/lib`: compatibility libraries the AppImage carries for old
  distributions. No binary of the app links them.
- Native modules built for musl and OpenBSD, which never load on a glibc
  Linux and name libraries that do not exist there.
- `firmware/dfu-util-static` and the Windows tools beside it,
  `dfu-util-static.exe` and `wdi-simple.exe`. See firmware updates below.

## Desktop entry

Electron names an app's desktop id after `desktopName` in its
`package.json` and, when that is missing as it is here, after its
`productName`: `Azeron Software.desktop`. That id is the window's Wayland app
id and the `desktop-entry` hint of every notification the app sends, and the
desktop looks the app's name and icon up by it. The entry is therefore
installed as `Azeron Software.desktop`; under any other name the taskbar
falls back to `StartupWMClass` and notifications show no icon. The build
reads `productName` from the app and fails when Azeron renames it.

## Programs the app runs

Per-application profile switching on KDE Wayland loads a KWin script through a
D-Bus command-line tool. The app tries `qdbus6`, `qdbus-qt6`, `qdbus`, `gdbus`
and `dbus-send` in that order and takes the first that answers `--version` with
success. Neither `gdbus` nor `dbus-send` does, so it needs a `qdbus`. NixOS'
Plasma module puts one on `PATH`, as Plasma's `qttools`. A configuration that
lists `qttools` in `environment.plasma6.excludePackages` loses the feature.

Firmware updates run `dfu-util` against the keypad's STM32 bootloader. The
AppImage carries a static `dfu-util` 0.11 in `firmware/`, which the app
tries to make executable in place and, when it cannot, copies to the system
temporary directory and runs from there. The store is read-only, so the
copy always happens, and on a system that mounts `/tmp` without exec rights
the run fails with `EACCES`. The package leaves that binary out; the app
then asks `which` for the `dfu-util` on `PATH`, and the wrapper puts nixpkgs'
`dfu-util` and `which` there. The firmware images themselves ship inside the app and
are not downloaded.

## Start at login

The app's start-at-login switch writes `~/.config/autostart/azeron-software.desktop`
with `Exec=` set to the binary that is running, a store path. That entry
skips the wrapper and stops working once the store path is collected after
an update. The desktop's own autostart, pointed at the installed desktop
entry, starts `azeron-software` from `PATH` and survives updates.

## Messages in the log that the package cannot change

Azeron's Electron 40.9.2 carries Chromium 144. Three of its startup
messages come from that Chromium and are gone in later versions; they need a
newer Electron from Azeron, not a package change.

- `Unable to set image transfer function` and `Failed to populate image
  description`: KWin 6.6 and later no longer offer the deprecated sRGB
  transfer function of the Wayland colour-management protocol. The window
  then carries no colour description and KWin shows it as sRGB, so nothing
  looks different. Chromium describes sRGB as gamma 2.2 from version 159 on,
  commit `bd9d9a2b1cd6`. Electron builds its feature list from the
  `--disable-features` switch alone, and the app replaces that switch with
  its own value at start, so `WaylandWpColorManagerV1` cannot be switched
  off from outside.
- `Invalid mime.cache file does not contain null prior to
  ALIAS_LIST_OFFSET`: an empty but valid shared-mime-info cache, such as the
  one Flatpak writes under `/var/lib/flatpak/exports`, is rejected and
  skipped. Chromium accepts it from version 159 on, commit `6205a0f9cc6c`.
- `StartTransientUnit ... UnitExists: Unit app-org.chromium.Chromium-<pid>.scope`:
  Chromium moves the browser process into its own systemd scope for the
  desktop portal, and a second request in Electron 40 finds the scope
  already there. The process is in its scope either way.

The app logs `No handler registered for 'get-profile-switch-notification'`
once at start: its window asks for that setting before its main process has
registered the handler. That race is in Azeron's code.

When a firmware scan runs, the app logs `dfu-util-static not found` and
`Falling back to system dfu-util` as warnings; that is the path the package
chooses, described under firmware updates.

## Network

The app opens no listening socket. It reaches the network only for Azeron's
web pages, images and videos shown in its window and for the update check.
Its built-in updater is electron-updater for AppImages, which stays inactive
outside an AppImage, so new versions arrive through this flake.

## udev rules

The rules file is Azeron's own, `linux/udev/99-azeron-devices.rules`,
installed under its own name. The app looks for its rules at
`/etc/udev/rules.d/99-azeron-devices.rules`, which is where NixOS places the
rules of every package in `services.udev.packages`, and offers to install them
with `pkexec` when they are missing.

## Updates

Azeron's update feeds are electron-updater files on its download server.
`live/latest.yml` names the newest version. `live/latest-linux.yml` should do
the same for Linux, but it serves the AppImage itself, so the updater reads
`latest.yml` and fetches `live/<version>/Azeron-Software-v<version>.AppImage`.
When that file is not published yet, the run ends as transient and is retried;
the Update workflow turns a week of such runs into an issue.
