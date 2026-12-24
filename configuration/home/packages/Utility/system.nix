{ pkgs, ... }:

{
  home.packages = with pkgs; [
    gdu
    file
    mission-center
    gnome-clocks
  ];
}
