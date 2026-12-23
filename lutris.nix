{ lib, pkgs, osConfig, ... }:
{
  config.programs.lutris = lib.mkIf osConfig.gamingHost {
    enable = true;

    # Use the same Steam package as NixOS
    steamPackage = osConfig.programs.steam.package;

    # Additional utilities
    extraPackages = with pkgs; [
      winetricks
      mangohud
      gamescope
      gamemode
      umu-launcher
    ];

    # Wine versions
    winePackages = with pkgs; [
      wineWow64Packages.full
    ];

    # Proton versions available through UMU
    protonPackages = with pkgs; [
      proton-ge-bin
    ];

    # Default Wine version
    defaultWinePackage = pkgs.wineWow64Packages.full;

    # Preserve existing runner settings
    runners.wine.settings.system.mangohud = true;
  };
}
