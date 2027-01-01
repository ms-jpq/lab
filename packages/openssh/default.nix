{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
in
{
  tracks = [
    {
      unit = "sshd";
      patterns = [ "etc/ssh/sshd_config[.]d/.*[.]conf" ];
      reload = true;
    }
  ];

  nixos = {
    environment.etc."ssh/authorized_keys.d/root".mode = "0444";
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
  };

  passthru.init-ssh-ca = pkgs.writeShellApplication {
    name = "ssh-ca";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      KEY=ssh-intermediate.key.pub
      if ! [[ -f .facts/$KEY ]]; then
        ${../unix/bin/sponge2.sh} ".facts/$KEY" sudo -- cat "$HOME/.local/secrets/$KEY"
      fi
      mkdir -p -- .encrypted
      ln -f -- ".facts/$KEY" .encrypted/
    '';
  };

  out = utils.runCommandPost "openssh" { inherit pkgs src; } ''
    mkdir -p -- "$out/etc/ssh/authorized_keys.d"
    {
      printf -- '%s' 'cert-authority,principals="root" '
      cat -- ${vars.encrypted}/ssh-intermediate.key.pub
    } > "$out/etc/ssh/authorized_keys.d/root"
  '';
}
