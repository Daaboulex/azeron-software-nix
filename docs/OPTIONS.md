# Options

Every option the modules of this flake declare. This file is generated from the module sources: change a description there, then run `nix run .#std-write-option-reference`.

## NixOS module

Declared in [module.nix](../module.nix).

### `programs.azeron-software.enable`

Whether to enable Azeron Software, with udev rules that let it reach Azeron keypads and their firmware bootloader.

Type: `boolean`. Default: `false`.

### `programs.azeron-software.package`

The azeron-software package to use.

Type: `package`. Default: `pkgs.azeron-software`.
