{
  inputs = {
    encrypted = {
      url = "path:./.encrypted";
      flake = false;
    };
    shellrc = {
      url = "tarball+https://codeload.github.com/ms-jpq/shell_rc/tar.gz/refs/heads/wang";
      flake = false;
    };
  };

  outputs =
    { encrypted, shellrc, ... }:
    let
      system = builtins.currentSystem;
      inherit (import shellrc { }) channels toolchains;
      inherit (channels) stable;
      inherit (stable) lib;
      buildInputs = import ./packages/nix/etc/local/nix/libexec/build-inputs.nix;
      package =
        src:
        import src (buildInputs {
          inherit src;
          pkgs = stable;
        });
      inherit (import ./packages/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
      machineNames = map baseNameOf (listModules ./machines);
      shell = stable.linkFarm "shell-rc" { "share/sh" = shellrc; };

      tools = stable.buildEnv {
        name = "lab-tools";
        paths = [
          shell
        ]
        ++ (with toolchains; conv ++ crypto ++ m4 ++ s3 ++ unix)
        ++ (with stable; [
          awscli2
          deploy-rs
          disko
          kompose
          kubectl
          kubernetes-helm
          kustomize
          nixos-anywhere
          opentofu
          python3
          rsync
        ])
        ++ lib.optional stable.stdenv.hostPlatform.isLinux stable.acl;
      };

      dev = stable.buildEnv {
        name = "lab-dev";
        paths = [
          shell
        ]
        ++ (with stable; [
          black
          gnumake
          hadolint
          isort
          jq
          mypy
          nixfmt
          nodejs
          opentofu
          prettier
          python3
          python3Packages.pip
          python3Packages.ssort
          shellcheck
          shfmt
          taplo
          tflint
          typescript
          (linkFarm "playwright" { "lib/playwright" = playwright-driver; })
        ]);
      };

      secrets = stable.writeShellApplication {
        name = "secrets";
        runtimeInputs = [
          tools
          (package ./packages/mtls).passthru.init-ca
        ];
        text = ''
          set -Eeuo pipefail
          shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

          mtls-ca
          for MACHINE in "$@"; do
            case "$MACHINE" in
            ${lib.concatMapStringsSep "|" lib.escapeShellArg machineNames})
              ./libexec/discover.sh "$MACHINE"
              ;;
            *)
              printf -- 'Unknown machine %s\n' "$MACHINE" >&2
              exit 2
              ;;
            esac
          done
        '';
      };
    in
    {
      nixosModules.gpg-builder.programs.gnupg.agent = {
        enable = true;
        enableExtraSocket = true;
      };
      legacyPackages.${system} = stable;
      packages.${system} = {
        default = tools;
        inherit dev secrets;
      };
      devShells.${system}.default = stable.mkShellNoCC {
        packages = [
          tools
          dev
        ];
      };
      t = import ./tests {
        pkgs = stable;
        inherit package;
      };
      machines = lib.genAttrs machineNames (
        machine:
        import ./libexec/building.nix {
          src = ./machines/${machine};
          pkgs = stable;
          inherit tools encrypted;
          shellrc = shellrc.outPath;
        }
      );
    };
}
