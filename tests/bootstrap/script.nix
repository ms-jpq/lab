{ pkgs, run, ... }:
let
  curl = pkgs.writeShellScriptBin "curl" ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    [[ ''${!#} == https://github.com/ms-jpq.keys ]]
    cat -- ./keys
  '';
  installer = pkgs.writeShellScript "nixos-anywhere" ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    printf '%s\n' "$GIT_CEILING_DIRECTORIES" "$@" > ./install
    exit "''${INSTALL_STATUS:-0}"
  '';
in
run "bootstrap-script" [ curl pkgs.jq pkgs.openssh pkgs.diffutils ] [ ../../machines/bootstrap.sh ]
  ''
    mkdir -p -- "$TMPDIR/lab"/{machines,var/nix/bin}
    cp -- ./machines/bootstrap.sh "$TMPDIR/lab/machines/"
    cd -- "$TMPDIR/lab"
    ln -sT -- ${installer} ./var/nix/bin/nixos-anywhere
    printf '%s\n' '{"spot":null,"lil":{"host":"192.0.2.2","user":"admin"}}' > ./inventory.json

    for ANSWER in no y YES ""; do
      STATUS=0
      bash ./machines/bootstrap.sh spot <<< "$ANSWER" || STATUS=$?
      [[ $STATUS == 130 && ! -e ./var/bootstrap && ! -e ./install ]]
    done

    for KEYS in "" invalid; do
      printf '%s\n' "$KEYS" > ./keys
      if bash ./machines/bootstrap.sh spot <<< yes; then
        exit 1
      fi
      [[ ! -e ./install ]]
    done

    ssh-keygen -q -t ed25519 -N "" -f ./key
    cp -- ./key.pub ./keys
    STATUS=0
    INSTALL_STATUS=1 bash ./machines/bootstrap.sh spot <<< yes > ./log || STATUS=$?
    [[ $STATUS == 1 ]]
    ! grep -Fq './main.sh --secrets' ./log || exit 1
    for MACHINE in spot lil; do
      TARGET=root@spot
      if [[ $MACHINE == lil ]]; then
        TARGET=admin@192.0.2.2
      fi
      DIR="$PWD/var/bootstrap/$MACHINE"
      HARDWARE="$DIR/hardware-configuration.nix"
      bash ./machines/bootstrap.sh "$MACHINE" <<< yes > ./log
      grep -Fxq "./main.sh --secrets --machine ''${MACHINE@Q}" ./log
      cmp -- ./keys "$DIR/extra/root/.ssh/authorized_keys"
      EXPECTED=(
        "$PWD/var"
        --flake ".#$MACHINE"
        --target-host "$TARGET"
        --build-on remote
        --extra-files "$DIR/extra"
        --generate-hardware-config nixos-generate-config "$HARDWARE"
        --option nix-path "bootstrap-hardware=$HARDWARE"
        --option pure-eval false
      )
      printf '%s\n' "''${EXPECTED[@]}" | diff -u -- ./install -
    done
  ''
