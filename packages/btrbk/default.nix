{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    btrbk
    coreutils
    (linkFarm "btrbk-templates" {
      "lib/systemd/system/2-btrbk@.service" = "${btrbk}/lib/systemd/system/btrbk.service";
      "lib/systemd/system/2-btrbk@.timer" = "${btrbk}/lib/systemd/system/btrbk.timer";
    })
  ];
}
