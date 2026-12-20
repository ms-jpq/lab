let
  tools = import ./tools.nix;
  rsy = "rsync --mkpath --recursive --links --keep-dirlinks --perms --prune-empty-dirs";
  packageDir = "$out/etc/local/nix/packages";
  prefixes = {
    layers = "layer-";
    machines = "machine-";
  };

  prefix = dir: prefixes.${baseNameOf (dirOf dir)} or "";
  name = dir: prefix dir + baseNameOf dir;
  packagePath = dir: "${packageDir}/${name dir}";
in
{
  src,
  pkgs,
  facts,
}:
let
  inherit (pkgs) lib;

  renderer = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../packages/unix/bin/m4.sh
      ../packages/unix/share/m4
      ./m4.sh
      ./render.sh
    ];
  };

  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  rsync =
    files: dst:
    let
      sources = map (file: "${file}/") (lib.toList files);
      exclude = lib.optionalString (dst == "$out") "--exclude=/default.nix";
    in
    ''${rsy} --chmod=u+w ${exclude} -- ${lib.escapeShellArgs sources} "${dst}/"'';

  render =
    dir: files:
    pkgs.runCommand (name dir)
      {
        nativeBuildInputs = [ tools.default ];
      }
      ''
        ${rsync files "$out"}
        bash ${renderer}/libexec/render.sh m4 "${dirOf dir}/${baseNameOf dir}" "$out" "${facts}" -DSHELL_RC=${tools.sh} -DMTLS_CA=${../.facts/mtls.ca.crt}
        ${rsy} --exclude=/etc/local/nix --exclude=/etc/nixos/flake.nix --exclude='*.m8.*' --exclude='!*' -- "$out/" "${dir}/default.nix" "${packagePath dir}/"
      '';

  collect =
    src:
    let
      spec = import src {
        inherit pkgs src;
        config = null;
        tracks = null;
      };
      files = spec.files or src;
      copy = if prefix src == "" then rsync files (packagePath src) else rsync (render src files) "$out";
    in
    lib.concatMap collect (spec.imports or [ ]) ++ [ copy ];

in
pkgs.runCommand "${name src}-fs"
  {
    nativeBuildInputs = [ tools.default ];
  }
  ''
    ${lib.concatLines (lib.unique (collect src))}
    bash ${./render.sh} deref "${packageDir}" "${packageDir}"
  ''
