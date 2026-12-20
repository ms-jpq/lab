{ src, encrypted }:
let
  machine = baseNameOf src;
  tools = import ./tools.nix;
  inherit (tools) pkgs;
  inherit (pkgs) lib;

  prefixes = {
    layers = "layer-";
    machines = "machine-";
  };

  args = {
    inherit pkgs;
    vars = { inherit machine encrypted; };
    config = null;
    packageNames = null;
    tracks = null;
  };

  collect =
    src:
    let
      module = import src (args // { inherit src; });
      kind = baseNameOf (dirOf src);
      name = baseNameOf src;
      relative = "${kind}/${name}";
    in
    lib.concatMap collect (module.imports or [ ])
    ++ [
      {
        inherit relative;
        spec = {
          name = "${prefixes.${kind} or ""}${name}.nix";
          path = src + "/default.nix";
        };
        sources = lib.imap0 (i: file: {
          name = "${toString i}/${relative}";
          path = "${file}";
        }) (lib.toList (module.files or src));
      }
    ];

  items = lib.reverseList (lib.unique (collect src));
  spec = pkgs.linkFarm "spec" (map (item: item.spec) items);
  stage = pkgs.linkFarm "sources" (lib.concatMap (item: item.sources) items);
  dirs = map (item: "${item.relative}/") items;

  renderer = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../packages/unix/bin/m4.sh
      ../packages/unix/share/m4
      ./compare-hash-swap.sh
      ./m4.sh
      ./render.sh
    ];
  };
in
pkgs.runCommand "machine-${machine}"
  {
    nativeBuildInputs = [ tools.default ];
    inherit encrypted machine;
    GNUPGHOME = "/run";
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit

    mkdir -p -- .facts cache var work/machines "$out/spec"
    {
      ln -sTnfr -- ${tools.default} var/nix
      ln -snfr -- ${../machines}/*/ work/machines/
      rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/*/./*/*/ work/
      ln -sTnfr -- work/layers layers
    }

    gpg --batch --quiet --no-autostart --no-default-keyring --keyring "$encrypted/$machine.public.gpg" --decrypt -- "$encrypted/$machine.env.asc" > .facts/mach.sec
    KEY="$(sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" -- .facts/mach.sec | tail -n 1)"
    bash ${renderer}/libexec/render.sh work cache .facts/mach.sec "$KEY"

    cp --recursive --dereference -- ${spec}/. "$out/spec/"
    DIRS=(${lib.escapeShellArgs dirs})
    rsync --recursive --links --perms --prune-empty-dirs --exclude=/default.nix --exclude=/disko.nix -- "''${DIRS[@]/#/work/}" "$out/"
  ''
