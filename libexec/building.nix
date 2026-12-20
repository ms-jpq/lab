{ src, encrypted }:
let
  buildInputs = import ../layers/nix/etc/local/nix/libexec/build-inputs.nix;
  tools = import ./tools.nix;
  inherit (tools) pkgs;
  inherit (pkgs) lib;

  machine = baseNameOf src;
  prefixes = {
    layers = "layer-";
    machines = "machine-";
  };

  readSSHKey = ''sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" | tail -n 1'';

  vars = {
    inherit machine encrypted;
    encryptedFacts = lib.escapeShellArg "${encrypted}/${machine}.env.asc";
    shellDecrypt =
      let
        publicKeyring = lib.escapeShellArg "${encrypted}/${machine}.public.gpg";
      in
      "gpg --batch --quiet --no-autostart --no-default-keyring --keyring ${publicKeyring} --decrypt";
    shellEncrypt = lib.trim ''
      {
        SSH_PUBKEY="$(${vars.shellDecrypt} < ${vars.encryptedFacts} | ${readSSHKey})"
        age --armor --encrypt --recipient "$SSH_PUBKEY"
      }
    '';
  };

  collect =
    src:
    let
      module = import src (buildInputs {
        inherit pkgs src vars;
      });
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
        out = "${module.out or src}";
      }
    ];

  items = lib.reverseList (lib.unique (collect src));
  spec = pkgs.linkFarm "spec" (map (item: item.spec) items);
  stage = pkgs.linkFarm "sources" (
    lib.genAttrs' items (item: lib.nameValuePair item.relative item.out)
  );
  dirs = map (item: "${item.relative}/") items;

  renderer = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../packages/unix/bin/m4.sh
      ../packages/unix/share/m4
      ./m4.sh
      ./render.sh
    ];
  };
in
pkgs.runCommand "machine-${machine}"
  {
    nativeBuildInputs = [ tools.default ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit

    mkdir -p -- .facts var work/machines
    {
      ln -sTnfr -- ${tools.default} var/nix
      ln -sTnf -- ${encrypted} work/.encrypted
      ln -snfr -- ${../machines}/*/ work/machines/
      rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/./*/*/ work/
      ln -sTnfr -- work/layers layers
    }

    ${vars.shellDecrypt} < ${vars.encryptedFacts} > .facts/mach.sec
    KEY="$(< .facts/mach.sec ${readSSHKey})"
    bash ${renderer}/libexec/render.sh work .facts/mach.sec "$KEY"

    DIRS=(${lib.escapeShellArgs dirs})
    rsync --recursive --links --perms --prune-empty-dirs --exclude=/default.nix --exclude=/disko.nix -- "''${DIRS[@]/#/work/}" "$out/"
    cp --recursive --dereference -- ${spec} "$out/etc/local/nix/spec"
  ''
