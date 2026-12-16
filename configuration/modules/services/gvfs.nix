# gvfs 虚拟文件系统。
{ pkgs, ... }:

{
  # 与 Home Manager 的 GIO_EXTRA_MODULES 保持同源。
  services.gvfs = {
    enable = true;
    package = pkgs.gvfs;
  };

  # avahi 的 .local mDNS 解析（没有 nss-mdns 时 avahi-daemon 会警告）。
  services.avahi.nssmdns4 = true;

  # Nautilus 的 Windows 网络发现（gvfsd-wsdd 需要 wsdd 守护进程）。
  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };
}
