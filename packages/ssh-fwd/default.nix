{ track, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services = track {
      template = "1-ssh-forward@";
      pattern = "etc/local/default/([^/]+)[.]sshfwd[.]env";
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
