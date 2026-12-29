{
  pkgs,
  bestclient,
  ...
}:

let
  # BestClient 的 SDL 默认走 X11/XWayland。XIM 在 LC_CTYPE=C 时解析
  # 非 ASCII 预编辑串（如 nv -> 女）会卡死在 libX11 的 mblen 循环里；
  # 用 SDL 原生 Wayland 后端可绕开 XIM，中文候选正常且不会挂起。
  bestclientWayland = (bestclient.packages.${pkgs.stdenv.hostPlatform.system}.default).overrideAttrs (old: {
    postFixup = (old.postFixup or "") + ''
      wrapProgram $out/bin/bestclient --set-default SDL_VIDEODRIVER wayland
    '';
  });
in

{
  home.packages = [
    bestclientWayland
  ];
}
