{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = [ pkgs.pdns-recursor ];
    systemd.packages = [
      (pkgs.linkFarm "powerdns-units" {
        "lib/systemd/system/1-powerdns@.service" =
          "${pkgs.pdns-recursor}/lib/systemd/system/pdns-recursor@.service";
      })
    ];
  };
}
