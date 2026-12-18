let
  flake = import ./flake.nix;
  host = flake.outputs {
    nixpkgs = builtins.getFlake flake.inputs.nixpkgs.url;
    hardware = ./hardware-configuration.nix;
  };
in
host.nixosConfigurations."-".config.system.build.toplevel
