{
  inputs = {
    shellrc = {
      url = "tarball+https://codeload.github.com/ms-jpq/shell_rc/tar.gz/refs/heads/wang";
      flake = false;
    };
  };

  outputs =
    { shellrc, ... }:
    let
      system = builtins.currentSystem;
      inherit (import shellrc { }) channels toolchains;
      inherit (channels) stable;
      inherit (stable) lib;
      building =
        src:
        import ./packages/building.nix {
          inherit src tools;
          pkgs = stable;
          shellrc = shellrc.outPath;
        };
      package = src: (building src).package;
      inherit (import ./packages/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
      machineNames = map baseNameOf (listModules ./machines);
      machines = lib.genAttrs machineNames (machine: (building ./machines/${machine}).build);
      shell = stable.linkFarm "shell-rc" { "share/sh" = shellrc; };

      tools = stable.buildEnv {
        name = "lab-tools";
        paths = [
          shell
          (stable.linkFarm "denv" { "bin/denv" = "${shellrc}/zsh/dev/bin/denv.py"; })
          (package ./packages/flux).passthru.init-flux-sops
          (package ./packages/mtls).passthru.init-mtls-ca
          (package ./packages/openvpn).passthru.init-tls-crypt
        ]
        ++ (with toolchains; conv ++ crypto ++ m4 ++ s3 ++ unix)
        ++ (with stable; [
          awscli2
          deploy-rs
          disko
          haproxy
          kompose
          kubectl
          kubernetes-helm
          kustomize
          nixos-anywhere
          openldap
          opentofu
          python3
          rsync
          s5cmd
          sequoia-chameleon-gnupg
          sequoia-sq
          sops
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
        inherit package tools;
      };
      nixosConfigurations = lib.genAttrs machineNames (
        name:
        import (stable.path + "/nixos/lib/eval-config.nix") {
          system = null;
          modules = [
            (stable.disko.src + "/module.nix")
            (import ./machines/bootstrap.nix { hardwareFile = <bootstrap-hardware>; })
            (package ./machines/${name}).bootstrap
            { networking.hostName = name; }
          ];
        }
      );
      inherit machines;
      selectedMachines =
        let
          hardware = lib.filter (entry: lib.hasPrefix "hardware/" entry.prefix) builtins.nixPath;
        in
        stable.linkFarm "machines" (lib.getAttrs (map (entry: baseNameOf entry.prefix) hardware) machines);
    };
}
