{
  pkgs,
  src,
  config ? { },
  packageNames ? [ ],
  vars ? { },
}:
{
  inherit
    pkgs
    src
    config
    packageNames
    vars
    ;
}
