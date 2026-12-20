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
          (package ./packages/mtls).passthru.init-ca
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

    in
    {
      nixosModules.gpg-builder.programs.gnupg.agent = {
        enable = true;
        enableExtraSocket = true;
      };
      legacyPackages.${system} = stable;
      packages.${system} = {
        default = tools;
        inherit dev;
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
      nixosConfigurations = lib.optionalAttrs (builtins.pathExists ./hardware-configuration.nix) (
        lib.genAttrs machineNames (
          name:
          import (stable.path + "/nixos/lib/eval-config.nix") {
            system = null;
            modules = [
              (stable.disko.src + "/module.nix")
              ./machines/bootstrap.nix
              ./machines/${name}/disko.nix
              ./hardware-configuration.nix
              {
                networking.hostName = name;
                users.users.root.openssh.authorizedKeys.keyFiles = [ ./machines/${name}/root.pub ];
              }
            ];
          }
        )
      );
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
