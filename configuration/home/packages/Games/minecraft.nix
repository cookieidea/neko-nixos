{ pkgs, bestclient, selfPackages, hmLib, ... }:

{
  home.packages = with pkgs; [
    # Wayland 版 Lunar Client。
    hmLib.lunarclientWayland
    bestclient.packages.${pkgs.stdenv.hostPlatform.system}.default

    selfPackages.bedrockboot
    selfPackages.purevox
  ];
}
