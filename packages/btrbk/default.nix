{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    btrbk
    coreutils
    (linkFarm "btrbk-templates" {
      "lib/systemd/system/btrbk@.service" = "${btrbk}/lib/systemd/system/btrbk.service";
      "lib/systemd/system/btrbk@.timer" = "${btrbk}/lib/systemd/system/btrbk.timer";
    })
  ];
}
