{ trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services = trackEtc {
      template = "1-ssh-forward@";
      pattern = "local/default/([^/]+)[.]sshfwd[.]env";
    };
    users = {
      users.ssh-fwd = {
        isSystemUser = true;
        group = "ssh-fwd";
      };
      groups.ssh-fwd = { };
    };
  };
}
