# 内核、systemd-boot 和启动参数。
{ ... }:

{
  # Chromium、Java、Waydroid 等高 VMA 应用使用更大的映射上限。
  boot.kernel.sysctl."vm.max_map_count" = 262144;

  boot.loader.timeout = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 20;
  };

  boot.supportedFilesystems = [ "btrfs" ];
  boot.initrd.supportedFilesystems = [ "btrfs" ];

  # LUKS（cryptroot）用 systemd initrd；TPM2 自动解锁（enroll 见 docs/install-btrfs.md）。
  boot.initrd.systemd.tpm2.enable = true;
  security.tpm2.enable = true;

  # LACT 的 AMD Overdrive 功能需要开放 amdgpu power feature mask。
  # 不在这里关闭 split-lock / CPUID 等内核安全或兼容性机制。
  boot.kernelParams = [
    "amdgpu.ppfeaturemask=0xffffffff"
    # 与 zram 功能重叠，保留 zram
    "zswap.enabled=0"
  ];

  # 用户切片交给 systemd-oomd 按压力回收，避免内核 OOM 之前桌面长时间卡死。
  systemd.oomd.enableUserSlices = true;
}
