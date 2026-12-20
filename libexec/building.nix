{ src, pkgs }:
let
  inherit (pkgs) lib;
  tools = import ./tools.nix;
  machine = baseNameOf src;
  packages = "etc/local/nix/packages";
  prefixes = {
    layers = "layer-";
    machines = "machine-";
  };

  collect =
    dir:
    let
      spec = import dir {
        inherit pkgs;
        src = dir;
        config = null;
        tracks = null;
      };
      prefix = prefixes.${baseNameOf (dirOf dir)} or "";
      name = prefix + baseNameOf dir;
      files = lib.toList (spec.files or dir);
    in
    lib.concatMap collect (spec.imports or [ ]) ++ map (file: { inherit name prefix file; }) files;

  trees = lib.reverseList (lib.unique (collect src));
  overlays = map (tree: "${tree.file}/./") (lib.filter (tree: tree.prefix != "") trees);
  farm = pkgs.linkFarm "machine-${machine}" (
    lib.imap0 (i: tree: {
      name = "${toString i}/${packages}/${tree.name}";
      path = tree.file;
    }) trees
  );
in
pkgs.writeShellScriptBin "build-${machine}" ''
  set -Eeuo pipefail
  shopt -s inherit_errexit nullglob globstar
  export PATH="${tools.default}/bin:$PATH"

  ROOT="var/tmp/machines/${machine}/fs"
  FACTS="''${1:-var/tmp/machines/${machine}/mach.sec}"
  KEY="$(sed -n -E "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\\1/p" -- "$FACTS" | tail -n 1)"
  CACHE=".secrets/${machine}/$(b3sum --no-names <<< "''${KEY:?}")"
  mkdir -p -- "$CACHE"

  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  rm -fr -- "$ROOT"
  RSYNC=(
    rsync --mkpath --recursive --relative --links --perms --chmod=u+w --prune-empty-dirs
    --exclude=/default.nix
    --exclude='/etc/local/credentials/*.m8.*'
    --exclude='/${packages}/*/etc/local/nix'
    --exclude='/${packages}/*/etc/nixos/flake.nix'
  )
  "''${RSYNC[@]}" -- ${lib.escapeShellArgs overlays} ${farm}/*/./${packages}/*/ "$ROOT/"

  for LINK in machines/${machine}/**/'!'*; do
    REL="''${LINK#machines/${machine}/}"
    ln -sfT -- "$PWD/$LINK" "$ROOT/$REL"
    case "$(readlink -- "$LINK")" in
      */.facts/*) rm -f -- "$ROOT/${packages}/machine-${machine}/$REL" ;;
      *) ln -sfT -- "$PWD/$LINK" "$ROOT/${packages}/machine-${machine}/$REL" ;;
    esac
  done
  ./libexec/render.sh "$ROOT" "$CACHE" "$FACTS" "$KEY"
''
