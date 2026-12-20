{
  pkgs,
  src,
  config ? { },
  packageNames ? [ ],
  tracks ? _: { },
  vars ? { },
}:
{
  inherit
    pkgs
    src
    config
    packageNames
    tracks
    vars
    ;
}
