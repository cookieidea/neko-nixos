# Noctalia scans a path source as a directory of plugin subdirectories.
# Expose only the plugins this config uses, not every plugin in the upstream repos.
{
  pkgs,
  noctalia-plugins,
  noctalia-community-plugins,
}:

{
  official = pkgs.runCommand "noctalia-official-plugins-slim" { } ''
    mkdir -p $out
    cp -r ${noctalia-plugins}/kaomoji $out/kaomoji
  '';
  community = pkgs.runCommand "noctalia-community-plugins-slim" { } ''
    mkdir -p $out
    cp -r ${noctalia-community-plugins}/mini-docker $out/mini-docker
  '';
}
