{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      fcgiwrap
      git
    ];
    systemd.packages = with pkgs; [
      (linkFarm "fcgiwrap-templates" {
        "lib/systemd/system/fcgiwrap@.service" = "${fcgiwrap.src}/systemd/fcgiwrap.service";
        "lib/systemd/system/fcgiwrap@.socket" = "${fcgiwrap.src}/systemd/fcgiwrap.socket";
      })
    ];
  };
}
