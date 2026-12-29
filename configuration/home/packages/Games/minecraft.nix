  {
    pkgs,
    selfPackages,
    hmLib,
    ...
}:

{
    home.packages = with pkgs; [
      # Wayland 版 Lunar Client。
      hmLib.lunarclientWayland
  
      selfPackages.purevox
  ];
}
