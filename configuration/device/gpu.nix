{ pkgs, lib, username, ... }:

let
  # 目录名必须与 nixpkgs ollama 包的 llamaBackend 命名一致：
  # rocm_v<clr major>_<clr minor>（见 pkgs/by-name/ol/ollama/package.nix）。
  # 不写死具体版本号，nixpkgs 升级 ROCm 后路径会自动跟随。
  rocmBackend = "rocm_v${lib.versions.major pkgs.rocmPackages.clr.version}_${lib.versions.minor pkgs.rocmPackages.clr.version}";
in

{
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;
  hardware.graphics.extraPackages = with pkgs; [
    vulkan-loader
    libva
  ];
  hardware.amdgpu.opencl.enable = true;
  environment.variables.ROC_ENABLE_PRE_VEGA = "1";

  # DDC/CI
  users.users.${username}.extraGroups = [ "i2c" ];
  hardware.i2c.enable = true;
  services.udev.extraRules = ''
    KERNEL=="i2c-[0-9]*", GROUP="i2c", MODE="0660"
  '';
  services.xserver.videoDrivers = [ "amdgpu" ];

  # ROCm 运行时
  systemd.tmpfiles.rules = let
    rocmEnv = pkgs.symlinkJoin {
      name = "rocm-combined";
      paths = with pkgs.rocmPackages; [ rocblas hipblas clr ];
    };
  in [
    "L+ /opt/rocm - - - - ${rocmEnv}"
    "d /.Trash 1777 root root - -"
  ];

  services.ollama = {
    enable = true;
    package = pkgs.ollama-rocm;
    # rocblas 只提供 gfx1030 内核，而本卡报告为 gfx1032
    rocmOverrideGfx = "10.3.0";
    # HIP 后端不在 ollama 默认扫描的目录下，不指过去就只加载 CPU 后端
    environmentVariables.GGML_BACKEND_PATH = "${pkgs.ollama-rocm}/lib/ollama/${rocmBackend}/libggml-hip.so";
  };
}
