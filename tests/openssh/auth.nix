{
  package,
  pkgs,
  fixturePackage,
  encrypted,
  ...
}:
let
  inherit
    (pkgs.nixos [
      (package ../../packages/openssh).nixos
      { system.stateVersion = pkgs.lib.trivial.release; }
    ])
    config
    ;
  sshd = config.environment.etc."ssh/sshd_config".source;
  dropins = ../../packages/openssh/etc/ssh/sshd_config.d;
  openssh = (fixturePackage ../../packages/openssh).out;
in
pkgs.runCommand "openssh-auth" { nativeBuildInputs = [ config.services.openssh.package ]; } ''
  set -Eeuo pipefail
  shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

  printf 'cert-authority,principals="root" %s\n' "$(< ${encrypted}/ssh-intermediate.key.pub)" > expected
  cmp expected ${openssh}/etc/ssh/authorized_keys.d/root

  substitute ${sshd} ./sshd_config --replace-fail /etc/ssh/sshd_config.d ${dropins}
  for USER in root nobody; do
    sshd -G -T -f ./sshd_config -C "user=$USER,host=client,addr=192.0.2.2" > "$out"
    grep -Fxi 'PasswordAuthentication no' "$out"
    grep -Fxi 'KbdInteractiveAuthentication no' "$out"
    grep -Fxi 'PubkeyAuthentication yes' "$out"
  done
''
