{
  pkgs,
  src,
  facts ? { },
}:
let
  source = pkgs.lib.cleanSourceWith {
    inherit src;
    filter = path: _: path != "${toString src}/build.nix" && baseNameOf path != ".gitignore";
  };
  context = pkgs.linkFarm "layer-context" [
    {
      name = "layers/${baseNameOf src}";
      path = source;
    }
  ];
  definitions = pkgs.lib.escapeShellArgs (
    pkgs.lib.mapAttrsToList (name: value: "--define=${name}=${toString value}") facts
  );
  m4Command = pkgs.writeShellScriptBin "m4.sh" ''
    SHELL=bash exec m4 --fatal-warnings --prefix-builtins --include=${context} ${definitions} ${../packages/unix/share/m4/prelude.m4} "$@"
  '';
  tools = ((import ../flake.nix).outputs { }).packages.${builtins.currentSystem}.default;
  render = pkgs.writeShellApplication {
    name = "render-m8";
    runtimeInputs = [
      tools
      m4Command
    ];
    text = ''
      umask 077
      exec bash ${./render.sh} m8 "$@"
    '';
  };
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [
      tools
      m4Command
    ];
    passthru = { inherit render; };
  }
  ''
    mkdir --parents -- "$out"
    cp --recursive --no-dereference -- "${source}/." "$out/"
    chmod --recursive -- u+w "$out"
    ${./render.sh} m4 "$out"
  ''
