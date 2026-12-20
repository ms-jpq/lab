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

  collect =
    dir:
    let
      module = import dir {
        inherit pkgs;
        src = dir;
        config = null;
        names = null;
        tracks = null;
      };
      kind = baseNameOf (dirOf dir);
      name = baseNameOf dir;
      relative = "${kind}/${name}";
    in
    lib.concatMap collect (module.imports or [ ])
    ++ [
      {
        inherit relative;
        spec = {
          name = "${prefixes.${kind} or ""}${name}.nix";
          path = dir + "/default.nix";
        };
        sources = lib.imap0 (i: file: {
          name = "${toString i}/${relative}";
          path = "${file}";
        }) (lib.toList (module.files or dir));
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
    inherit encrypted;
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit

    export -- GNUPGHOME="$PWD/gnupg"
    mkdir -m 0700 -- "$GNUPGHOME"
    ln -sTnfr -- /run/lab-gpg/S.gpg-agent "$GNUPGHOME/S.gpg-agent"
    gpg --batch --quiet --import /run/lab-gpg/public.gpg

    gpg --batch --quiet --decrypt -- "$encrypted/${machine}.env.gpg" > .facts/mach.sec
    gpg --batch --quiet --decrypt -- "$encrypted/${machine}.pem.gpg" > .facts/${machine}.pem
    gpg --batch --quiet --decrypt -- "$encrypted/mtls.ca.crt.gpg" > .facts/mtls.ca.crt
    {
      ln -sTnfr -- ${tools.default} var/nix
      ln -snfr -- ${../machines}/*/ work/machines/
      rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/*/./*/*/ work/
      ln -sTnfr -- work/layers layers
    }

    KEY="$(sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" -- .facts/mach.sec | tail -n 1)"
    bash ${renderer}/libexec/render.sh work cache .facts/mach.sec "$KEY"

    mkdir -p -- .facts cache var work/machines "$out/spec"
    cp --recursive --dereference -- ${spec}/. "$out/spec/"
    DIRS=(${lib.escapeShellArgs dirs})
    rsync --recursive --links --perms --prune-empty-dirs --exclude=/default.nix --exclude=/disko.nix -- "''${DIRS[@]/#/work/}" "$out/"
  ''
