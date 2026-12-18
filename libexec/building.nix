{
  pkgs,
  src,
  facts,
  layers ? [ ],
  packages ? [ ],
}:
let
  source = pkgs.lib.cleanSourceWith {
    inherit src;
    filter = path: _: path != "${toString src}/build.nix" && baseNameOf path != ".gitignore";
  };
  m4Command = pkgs.writeShellScriptBin "m4.sh" ''
    exec -- ${../packages/unix}/bin/m4.sh --include="$PWD" "$@"
  '';
  tools = ((import ../flake.nix).outputs { }).packages.${builtins.currentSystem}.default;
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [
      tools
      m4Command
    ];
    M4_FACTS = facts;
  }
  ''
    mkdir --parents -- "$out" layers overlay
    ln --symbolic -- "${source}" "layers/${baseNameOf src}"
    cp --recursive --no-dereference -- "${source}/." overlay/
    chmod --recursive -- u+w overlay
    ${./render.sh} m4 overlay
    for layer in ${pkgs.lib.escapeShellArgs layers}; do
      cp --recursive --no-dereference -- "$layer/." "$out/"
      chmod --recursive -- u+w "$out"
    done
    cp --recursive --no-dereference -- overlay/. "$out/"
    chmod --recursive -- u+w "$out"
    ${pkgs.lib.concatMapStringsSep "\n" (package: ''
      mkdir --parents -- "$out/etc/local/nix/packages/${baseNameOf package}"
      cp --recursive --no-dereference -- "${package}/." "$out/etc/local/nix/packages/${baseNameOf package}/"
    '') packages}
  ''
