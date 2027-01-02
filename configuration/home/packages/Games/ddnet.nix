{
  selfPackages,
  ...
}:

{
  home.packages = [
    selfPackages.novaclient
  ];
}
