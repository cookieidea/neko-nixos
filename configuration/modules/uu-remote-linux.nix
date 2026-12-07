# 网易 UU 远程被控端（非官方 Linux 实现，uu-remote-linux）。
# 替代原先基于官方 deb 重打包的 uuyc：官方下载接口是「永远最新版」签名
# 链接，hash 不可复现，每次上游重传都会让构建失败。
{
  pkgs,
  lib,
  ...
}:

{
  services.uu-remote-linux = {
    enable = true;

    # 上游 0.2.77 的 terminal::tests 里有个 PID 比较的竞态断言
    # （interrupt_reaches_foreground_job_without_exiting_shell），
    # 在 Nix 沙箱里稳定失败：left 6548 != right 6546。属于测试自身
    # 的问题而非功能缺陷，这里跳过测试阶段。
    package = pkgs.uu-remote-linux.overrideAttrs (_: {
      doCheck = false;
    });

    # niri 是 Wayland 会话，远程控制需要 uinput 注入键鼠。
    uinput.enable = true;

    settings = {
      UU_DESKTOP_BACKEND = "wayland";
    };
  };

  # 上游模块把服务挂到 graphical-session.target 上，登录即自启。
  # 这里清空 wantedBy：保留服务定义，需要时手动
  # `systemctl --user start uuremote-native` 启动。
  systemd.user.services.uuremote-native.wantedBy = lib.mkForce [ ];
}
