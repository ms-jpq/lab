{ package, pkgs, ... }:
let
  inherit (pkgs) lib;
  inherit (import ../../packages/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
  machines = listModules ../../machines;
  sources = src: [ src ] ++ lib.concatMap sources ((package src).imports or [ ]);
  rules =
    src:
    let
      dir = src + "/etc/local/nftables";
    in
    lib.optionals (builtins.pathExists dir) (
      lib.filter (file: lib.hasSuffix ".nft" (baseNameOf file)) (lib.filesystem.listFilesRecursive dir)
    );
  render =
    src:
    let
      name = baseNameOf src;
      facts = lib.importJSON (../../.facts/machines + "/${name}.json");
      interfaces = lib.filterAttrs (key: _: builtins.match "ENV_.*_IFS?" key != null) facts;
      flags = lib.mapAttrsToList (
        key: value: "-D${key}=${lib.concatStringsSep "," (lib.toList value)}"
      ) interfaces;
      entry =
        file:
        let
          filename = lib.removePrefix "!" (baseNameOf file);
          path = "${baseNameOf (dirOf file)}/${filename}";
          source = builtins.toFile filename (builtins.readFile file);
        in
        lib.nameValuePair (lib.replaceStrings [ ".m4." ] [ "." ] path) (
          if lib.hasSuffix ".m4.nft" path then
            pkgs.runCommand "${name}-${filename}" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
              m4 --prefix-builtins --fatal-warnings ${lib.escapeShellArgs flags} ${../../packages/unix/lib/libexec/m4}/prelude.m4 ${source} > "$out"
            ''
          else
            source
        );
    in
    lib.nameValuePair name (
      pkgs.linkFarm "rules-${name}" (lib.genAttrs' (lib.concatMap rules (lib.unique (sources src))) entry)
    );
in
{
  name = "nftables-generated";
  requiredFeatures.kvm = false;
  nodes.machine = {
    environment = {
      systemPackages = [ pkgs.nftables ];
      etc."rules".source = pkgs.linkFarm "rules" (lib.listToAttrs (map render machines));
    };
    users = {
      groups.squid = { };
      users.squid = {
        isSystemUser = true;
        group = "squid";
      };
    };
  };
  testScript = ''
    from shlex import quote

    machine.wait_for_unit("multi-user.target")
    for host in machine.succeed("ls /etc/rules").split():
        with subtest(host):
            commands = [
                f"nft --optimize -- 'include \"/etc/rules/{host}/{layer}.d/*.nft\";'"
                for layer in ["base", "overlay", "overlay", "base", "overlay"]
            ]
            machine.succeed("unshare --net sh -ec " + quote("\n".join(commands)))
  '';
}
