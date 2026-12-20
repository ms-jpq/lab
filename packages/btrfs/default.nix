{ ... }:
{
  imports = [
    ../btrbk
  ];

  nixos =
    { lib, ... }:
    {
      options.assertions = lib.mkOption {
        apply = builtins.filter (
          a: a.assertion || !(lib.hasInfix "services.btrfs.autoScrub.fileSystems" a.message)
        );
      };

      config = {
        boot.supportedFilesystems = [ "btrfs" ];
        services.btrfs.autoScrub.enable = true;
      };
    };
}
