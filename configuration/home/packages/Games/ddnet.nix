{
  pkgs,
  bestclient,
  ...
}:

{
  home.packages = [
    bestclient.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
