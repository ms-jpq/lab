{ ... }:
{
  tracks = [
    {
      unit = "1-ssh-forward@";
      patterns = [ "etc/local/default/([^/]+)[.]sshfwd[.]env" ];
    }
  ];

  nixos = {
    users = {
      users.ssh-fwd = {
        isSystemUser = true;
        group = "ssh-fwd";
      };
      groups.ssh-fwd = { };
    };
  };
}
