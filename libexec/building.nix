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

  mapping = {
    bin = "etc/local/nix/fs/bin";
    etc = "etc/local/nix/fs/etc";
    lib = "etc/local/nix/fs/lib";
    libexec = "etc/local/nix/fs/libexec";
    share = "etc/local/nix/fs/share";
  };
in
pkgs.runCommand "machine-${machine}"
  {
    nativeBuildInputs = [ tools.default ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    mkdir -p -- work/{var,machines}
    cd -- work

    ln -sTnfr -- ${tools.default} var/nix
    ln -sTnfr -- ${encrypted} .encrypted
    ln -snfr -- ${../machines}/*/ machines/
    rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/./*/*/ .

    shopt -u failglob
    for LINK in machines/${machine}/etc/local/credentials/'!'*.asc; do
      NAME="''${LINK##*/!}"
      ${vars.shellDecrypt} < "$LINK" > "''${LINK%/*}/''${NAME%.asc}"
      rm -f -- "$LINK"
    done

    KEY="$(${vars.shellDecrypt} < ${vars.encryptedFacts} | tee mach.sec | ${readSSHKey})"
    bash ${renderer}/libexec/render.sh . mach.sec "$KEY"

    rsync --recursive --links --perms --prune-empty-dirs --exclude=/default.nix --exclude=/disko.nix -- ${lib.escapeShellArgs dirs} merged/
    cd -- merged

    mkdir -p -- "$out/etc/local"
    mv -- etc/local/nix "$out/etc/local/"
    mv -- etc/nixos "$out/etc/"

    ${lib.toShellVars { inherit mapping; }}
    for SRC in *; do
      DST="$out/''${mapping[$SRC]:-$SRC}"
      mkdir -p -- "''${DST%/*}"
      mv -- "$SRC" "$DST"
    done
    cp -r --dereference -- ${spec} "$out/etc/local/nix/spec"
  ''
