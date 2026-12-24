# 时区、locale 和输入法。
{ pkgs, lib, ... }:

let
  rimeAddon = pkgs.fcitx5-rime.override {
    rimeDataPkgs = [
      pkgs.rime-data
      pkgs.rime-wanxiang
    ];
  };
  # fcitx5-configtool 包会附带“键盘布局测试器”（kbd-layout-viewer5），这里不带 configtool。
  fcitx5Package = pkgs.qt6Packages.fcitx5-with-addons.override {
    withConfigtool = false;
    addons = [ rimeAddon ];
  };
in

{
  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "zh_CN.UTF-8";

  # Fcitx5 + Rime / 雾凇拼音 + 万象拼音。
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    package = lib.mkForce fcitx5Package;
    fcitx5 = {
      waylandFrontend = true;
      addons = [ rimeAddon ];
      # 不使用 fcitx5-chinese-addons：其 QtWebEngine 依赖在当前工具链下无法构建。
    };
  };
}
