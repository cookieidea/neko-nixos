{ pkgs, ... }:

{
  home.packages = with pkgs; [
    hicolor-icon-theme
    font-awesome
    kdePackages.breeze
    nwg-look
    matugen
  ];
}
