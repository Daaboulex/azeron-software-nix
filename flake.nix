{
  description = "Azeron Software, the configuration app for Azeron keypads, packaged for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    std = {
      url = "github:Daaboulex/nix-packaging-standard/release";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.git-hooks.follows = "git-hooks";
    };
  };

  outputs =
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      imports = [ inputs.std.flakeModules.base ];

      flake.overlays.default = final: _prev: {
        azeron-software = final.callPackage ./package.nix { };
      };

      flake.nixosModules.default = import ./module.nix;

      perSystem =
        {
          lib,
          system,
          self',
          ...
        }:
        let
          pkgsAllowingOnlyAzeronUnfree = import inputs.nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: lib.getName pkg == "azeron-software";
            overlays = [ self.overlays.default ];
          };
        in
        {
          packages.azeron-software = pkgsAllowingOnlyAzeronUnfree.azeron-software;
          packages.default = self'.packages.azeron-software;

          std.option-reference."NixOS module" = ./module.nix;

          checks.gui-starts-bare = inputs.std.lib.guiStartsBare {
            pkgs = pkgsAllowingOnlyAzeronUnfree;
            app = self'.packages.azeron-software;
            # why: without a graphics card Electron at times never reports a hidden window as ready, https://github.com/electron/electron/issues/48859
            program = pkgsAllowingOnlyAzeronUnfree.writeShellScript "azeron-software-started-again-without-a-window" ''
              start=(${lib.getExe self'.packages.azeron-software} --ozone-platform=x11)
              ${pkgsAllowingOnlyAzeronUnfree.coreutils}/bin/timeout 50 "''${start[@]}"
              status=$?
              [ "$status" -eq 124 ] || exit "$status"
              exec "''${start[@]}"
            '';
            absent = {
              sharp = "libvips looks for a program of its caller's name to guess its own folder, and works without";
              "libva.so.2" = "Chromium decodes video with it, and the app plays none";
            }
            // lib.genAttrs [ "qdbus6" "qdbus-qt6" "qdbus" "gdbus" "dbus-send" ] (
              _: "the app takes the desktop's own qdbus, see docs/DESIGN.md"
            );
          };

          std.vm.keypads = {
            usb = true;
            pkgs = pkgsAllowingOnlyAzeronUnfree;
            nodes.machine = {
              imports = [ self.nixosModules.default ];
              programs.azeron-software.enable = true;
              services.getty.autologinUser = "alice";
              users.users.alice.isNormalUser = true;
            };
            testScript = ''
              machine.wait_until_succeeds("loginctl list-sessions | grep alice")

              with subtest("the user opens a keypad"):
                  keypad = usb.plug("16d0", "0bd7")
                  assert usb.opens("alice", keypad.hidraw), keypad
                  assert usb.opens("alice", keypad.node), keypad

              with subtest("and its bootloader, which takes new firmware"):
                  assert usb.opens("alice", usb.plug("0483", "df11", hid=False).node)

              with subtest("another device stays closed"):
                  assert not usb.opens("alice", usb.plug("0483", "ffff").hidraw)
            '';
          };

          checks.module-eval-nixos = inputs.std.lib.nixosModuleCheck {
            inherit (inputs) nixpkgs;
            inherit system;
            overlays = [ self.overlays.default ];
            module = ./module.nix;
            config = {
              nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "azeron-software";
              programs.azeron-software.enable = true;
            };
          };
        };
    };
}
