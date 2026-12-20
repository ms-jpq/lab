{
  inputs = {
    encrypted = {
      url = "path:./.encrypted";
      flake = false;
    };
    shellrc = {
      url = "github:ms-jpq/shell_rc/wang";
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
      tests = lib.filesystem.packagesFromDirectoryRecursive {
        directory = ./tests;
        callPackage = file: _: stable.testers.runNixOSTest (import file { inherit package; });
      };

      tools = stable.buildEnv {
        name = "lab-tools";
        paths = [
          (stable.linkFarm "shell-rc" { "share/sh" = shellrc; })
        ]
        ++ (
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
          ++ nix
          ++ unix
        )
        ++ (with stable; [
          (package ./packages/nginx).nixos.services.nginx.package
          awscli2
          deploy-rs
          disko
          ffmpeg-headless
          kompose
          kubectl
          kubernetes-helm
          kustomize
          nixos-anywhere
          rsync
          ruby
          (linkFarm "playwright" {
            "lib/ffmpeg" = "${ffmpeg-headless.lib}/lib";
            "lib/playwright" = playwright-driver;
            "share/playwright" = playwright-driver.selectBrowsers {
              withChromium = false;
              withChromiumHeadlessShell = false;
              withWebkit = false;
              withFfmpeg = false;
            };
          })
        ])
        ++ lib.optional stable.stdenv.hostPlatform.isLinux stable.acl;
      };

      discover =
        target:
        if target == "mtls-ca" then
          (package ./packages/mtls).passthru.init-ca
        else
          stable.writeShellApplication {
            name = "secrets-${target}";
            runtimeInputs = [ tools ];
            text = ''
              set -Eeuo pipefail
              shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

              exec ./libexec/discover.sh ${lib.escapeShellArg target}
            '';
          };
    in
    {
      nixosModules.gpg-builder.programs.gnupg.agent = {
        enable = true;
        enableExtraSocket = true;
      };
      legacyPackages.${system} = stable;
      packages.${system}.default = tools;
      devShells.${system}.default = stable.mkShellNoCC {
        packages = [ tools ];
      };
      t = tests // {
        all = stable.linkFarmFromDrvs "vm-tests" (lib.collect lib.isDerivation tests);
      };
      secrets = lib.genAttrs (machineNames ++ [ "mtls-ca" ]) discover;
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
