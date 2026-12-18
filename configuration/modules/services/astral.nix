# Astral TUN 需要 CAP_NET_ADMIN，但 GUI 把 core 释放到用户可写的
# ~/.local/share/astral-core/app/ 下运行。直接对那里 setcap 等于允许用户
# 替换后提权，故每次都从只读 store 取副本、设 cap、原子改名就位。
{ pkgs, username, selfPackages, ... }:

let
  storeCore = "${selfPackages.astral}/app/astral-core";
  coreDir = "/home/${username}/.local/share/astral-core/app";
  core = "${coreDir}/astral-core";
  # staging 必须是 root 专属目录，且与目标同文件系统（/home 是独立子卷时
  # /home/.astral-core 与用户目录仍在同一挂载点），rename 才是原子的、
  # 不会跨文件系统复制丢失 capability xattr。
  stageDir = "/home/.astral-core";
  setcap = "${pkgs.libcap.out}/bin/setcap";
  getcap = "${pkgs.libcap.out}/bin/getcap";
in
{
  systemd.services.astral-core-capability = {
    description = "Install Astral core from store with CAP_NET_ADMIN";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "astral-core-capability" ''
        set -eu

        # 目录由 GUI 创建，尚未出现时等 path unit 再触发
        [ -d "${coreDir}" ] || exit 0

        # 已就位且一致则跳过
        if [ -f "${core}" ] && cmp -s "${storeCore}" "${core}" \
           && ${getcap} "${core}" 2>/dev/null | grep -q 'cap_net_admin=ep'; then
          exit 0
        fi

        # 在 root 专属目录里 install + setcap，再原子 rename 到目标位置。
        # 不能把临时文件放在用户可写目录：用户可在 install 与 setcap 之间
        # 替换文件，把 cap 挂到自己的二进制上。
        [ -d "${stageDir}" ] || install -d -m 0700 -o root -g root "${stageDir}"
        chown root:root "${stageDir}"
        chmod 0700 "${stageDir}"

        tmp="${stageDir}/astral-core.new"
        cleanup() {
          rm -f "$tmp"
        }
        trap cleanup EXIT

        install -o root -g root -m 0755 "${storeCore}" "$tmp"
        ${setcap} cap_net_admin=ep "$tmp"
        mv -f "$tmp" "${core}"
      '';
    };
  };

  systemd.paths.astral-core-capability = {
    wantedBy = [ "paths.target" ];
    pathConfig = {
      # 不要同时用 PathExists：服务退出后会立刻再次满足条件，触发到
      # start-limit-hit
      PathChanged = core;
      Unit = "astral-core-capability.service";
    };
  };
}
