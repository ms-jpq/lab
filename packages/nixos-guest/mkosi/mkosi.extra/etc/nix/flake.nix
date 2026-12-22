{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
  };

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      systems = builtins.filter (lib.hasSuffix "-linux") lib.systems.flakeExposed;
    in
    {
      packages = lib.genAttrs systems (system: {
        default =
          with nixpkgs.legacyPackages.${system};
          buildEnv {
            name = "ubuntu-guest-tools";
            extraOutputsToInstall = [ "man" ];
            paths = [
              (linkFarm "uuidgen" { "bin/uuidgen" = "${util-linux.bin}/bin/uuidgen"; })
              acl
              bat
              bind.dnsutils
              cmake
              curl
              fd
              file
              fzf
              gawk
              git
              git-lfs
              gnumake
              gnutar
              htop
              iproute2
              jq
              less
              lsof
              man
              man-pages
              neovim
              netcat-openbsd
              pkg-config
              psmisc
              python3
              ripgrep
              rsync
              socat
              sqlite
              time
              tmux
              tree
              wget
              xz
              yq
              zsh
              zstd
            ];
          };
      });
    };
}
