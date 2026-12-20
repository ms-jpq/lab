{
  inputs.encrypted = {
    url = "path:./.encrypted";
    flake = false;
  };

  outputs =
    inputs:
    let
      inherit (inputs) encrypted;
      src = fetchTarball "https://github.com/ms-jpq/shell_rc/archive/refs/heads/wang.tar.gz";
      inherit (import src { }) channels toolchains;
      inherit (channels) stable;

      nix = stable.buildEnv {
        name = "lab-tools";
        paths =
          (
            with toolchains;
            conv
            ++ crypto
            ++ docker
            ++ javascript
            ++ m4
            ++ python
            ++ s3
            ++ sh
            ++ terraform
            ++ toml
            ++ toolchains.nix
            ++ unix
          )
          ++ (with stable; [
            awscli2
            deploy-rs
            disko
            kompose
            kubectl
            kubernetes-helm
            kustomize
            nixos-anywhere
            rsync
          ])
          ++ stable.lib.optional stable.stdenv.hostPlatform.isLinux stable.acl;
        postBuild = ''ln -sTnfr -- ${src} "$out/share/sh"'';
      };
    in
    {
      nixosModules.gpg-builder = {
        programs.gnupg.agent = {
          enable = true;
          enableExtraSocket = true;
        };
      };
      legacyPackages.${builtins.currentSystem} = stable;
      packages.${builtins.currentSystem}.default = nix;
      devShells.${builtins.currentSystem}.default = stable.mkShellNoCC {
        packages = [ nix ];
      };
      secrets.mtls-ca = stable.writeShellApplication {
        name = "mtls-ca";
        runtimeInputs = with stable; [
          coreutils
          gnupg
          openssl
          util-linux
        ];
        text = ''
          CA=.encrypted/mtls.ca.pem.asc
          if [[ -f $CA ]]; then
            exit 0
          fi

          WORK="$(mktemp -d)"
          trap 'rm -fr -- "$WORK"' EXIT

          bash ${./packages/local-certs/bin/local-cert.sh} --mode ca --name lab --out-cert "$WORK/ca.crt" --out-key "$WORK/ca.key" --out-pem /dev/stdout | gpg --batch --default-recipient-self --armor --encrypt > "$WORK/ca.asc"

          mv --no-clobber -- "$WORK/ca.asc" "$CA"
        '';
      };
      machines = builtins.mapAttrs (
        machine: _:
        import ./libexec/building.nix {
          src = ./machines + "/${machine}";
          inherit encrypted;
        }
      ) (import ./libexec/machines.nix);
    };
}
