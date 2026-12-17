{ ... }:

{
  imports = [
    ./system.nix
    ./hardware.nix
    ./virtualisation.nix
    ./communication.nix
    ./storage.nix
    ./custom.nix
  ];
}
