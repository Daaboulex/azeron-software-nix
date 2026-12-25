# Azeron Software (Nix)

Azeron Software is the configuration app for Azeron keypads. It maps keys,
keeps profiles, calibrates the analog stick and updates the keypad's
firmware. This flake packages Azeron's official Linux release for NixOS,
together with Azeron's udev rules.

It runs on x86_64 Linux only, because Azeron publishes no other Linux build.
Azeron calls its Linux app experimental.

## Install

Add the flake:

```nix
{
  inputs.azeron-software-nix = {
    url = "github:Daaboulex/azeron-software-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

Then import the module and switch it on. The app is unfree.

```nix
{
  imports = [ inputs.azeron-software-nix.nixosModules.default ];
  nixpkgs.overlays = [ inputs.azeron-software-nix.overlays.default ];
  nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "azeron-software";

  programs.azeron-software.enable = true;
}
```

The module installs the app and Azeron's udev rules, which let it reach the
keypads and their firmware bootloader. Replug a keypad that was connected
before the rules were installed. Every option is listed in
[docs/OPTIONS.md](docs/OPTIONS.md).

## Use

Start Azeron Software from the application menu, or run `azeron-software`.
It keeps its settings and profiles in `~/.config/Azeron Software`.

To try it without installing it, run:

```bash
nix run github:Daaboulex/azeron-software-nix
```

The keypads stay out of its reach until the udev rules are installed.

To start it at login, add Azeron Software in the desktop's own autostart
settings. The app's own start-at-login switch writes the path of the build
that is running, which stops working once an update removes that build.

## When something does not work

- No window appears on Wayland. The app waits for Electron to report the window
  as ready before it shows it, and an [open Electron
  bug](https://github.com/electron/electron/issues/48859) at times keeps that
  report back. Start it with `azeron-software --ozone-platform=x11`.
- Anything else: the app writes its log to
  `~/.config/Azeron Software/combined.log`. Open an issue with the bug form and
  attach that log.

## More

- [docs/DESIGN.md](docs/DESIGN.md): how the package is built from Azeron's
  AppImage and why.
- [docs/OPTIONS.md](docs/OPTIONS.md): every option of the NixOS module.

## License

The Nix packaging in this repository is under the MIT license, see
[LICENSE](LICENSE). Azeron Software itself is proprietary and unfree.
