# 浏览器。
{ pkgs, ... }:

let
  # Chrome 默认不开 VA-API。AMD 显卡驱动支持 H264/AV1 硬解，加上开关让视频
  # 走 GPU，省 CPU。包一层 symlinkJoin 保留原来的 desktop 文件和图标。
  google-chrome-hwaccel = pkgs.symlinkJoin {
    name = "google-chrome-hwaccel-${pkgs.google-chrome.version}";
    paths = [ pkgs.google-chrome ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      # 原来的 google-chrome 指向 google-chrome-stable，改成指向包内同名文件，
      # 这样两个名字都会走到加了参数的脚本。
      rm "$out/bin/google-chrome"
      ln -s google-chrome-stable "$out/bin/google-chrome"

      wrapProgram "$out/bin/google-chrome-stable" \
        --add-flags "--enable-features=VaapiVideoDecodeLinuxGL,VaapiVideoEncoder,VaapiIgnoreDriverChecks" \
        --add-flags "--enable-accelerated-video-decode" \
        --add-flags "--ignore-gpu-blocklist"
    '';
  };
in
{
  home.packages = [
    google-chrome-hwaccel
  ];
}
