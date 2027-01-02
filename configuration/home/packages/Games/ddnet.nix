{
  pkgs,
  bestclient,
  selfPackages,
  ...
}:

{
  home.packages = [
    bestclient.packages.${pkgs.stdenv.hostPlatform.system}.default
    selfPackages.novaclient
  ];
}
