{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services = tracks [
      {
        unit = "1-ssh-forward@";
        pattern = "etc/local/default/([^/]+)[.]sshfwd[.]env";
      }
    ];
    users = {
      users.ssh-fwd = {
        isSystemUser = true;
        group = "ssh-fwd";
      };
      groups.ssh-fwd = { };
    };
  };
}
