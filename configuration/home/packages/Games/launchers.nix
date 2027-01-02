{ pkgs, selfPackages, ... }:

{
  home.packages = with pkgs; [
    lutris
    protonplus
    epic-games-launcher
    # nixpkgs 版非 flatpak 沙箱封装，关闭启动时的 Unsupported Environment 提示。
    (bottles.override { removeWarningPopup = true; })
    # Deadlock 的 MOD 管理器（自建包，上游只发 deb）。
    selfPackages.deadlock-mod-manager
  ];

  # we-proton 放进 Steam 的 compatibilitytools.d —— Steam 和 Bottles 都从
  # 这个目录扫 Proton 运行器（Bottles 不读 STEAM_EXTRA_COMPAT_TOOLS_PATHS）。
  home.file.".local/share/Steam/compatibilitytools.d/we-proton-${selfPackages.we-proton-bin.version}".source =
    selfPackages.we-proton-bin.steamcompattool;
}
