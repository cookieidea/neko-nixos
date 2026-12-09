# osu! 本体（官方构建）。
{ pkgs, ... }:

{
  home.packages = with pkgs; [
    osu-lazer-bin
  ];
}
