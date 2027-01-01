{ pkgs, selfPackages, bilihud, cooknixvim, ... }:

let
  # 上游包的 makeWrapperArgs 里写死了 "${qtWrapperArgs[@]}"，新版 nixpkgs
  # 的 makeCWrapper 不接受这个字面量而报错。这里清空它，Qt 插件路径由
  # wrapQtAppsHook 自己处理。上游还把 version 设为 flake 短 rev
  # （如 f8a00d8），新 nixpkgs 的 pythonMetadataCheckPhase 会按 PEP 440
  # 校验并拒绝；带 unstable- 前缀的版本会跳过该校验。
  bilihudPkg = (bilihud.packages.${pkgs.stdenv.hostPlatform.system}.default)
    .overrideAttrs (old: {
      makeWrapperArgs = [ ];
      version = "unstable-${old.version}";
    });
in
{
  home.packages = with pkgs; [
    selfPackages.niri-sidebar
    selfPackages.nyxniri-scratch-menu
    selfPackages.pins
    splayer-next
    selfPackages.ab-download-manager
    selfPackages.tabby-terminal
    selfPackages.astral
    # 壁纸管理器（来自 neko-pkgs，自带 open-wallpaper-engine 场景插件）。
    selfPackages.waywallen
    bilihudPkg
    cooknixvim.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
