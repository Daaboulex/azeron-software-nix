{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.azeron-software;
in
{
  options.programs.azeron-software = {
    enable = lib.mkEnableOption "Azeron Software, with udev rules that let it reach Azeron keypads and their firmware bootloader";
    package = lib.mkPackageOption pkgs "azeron-software" { };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];
  };
}
