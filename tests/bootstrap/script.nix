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
  '';
in
run "bootstrap-script"
  [ curl pkgs.jq pkgs.openssh pkgs.diffutils pkgs.getopt ]
  [ ../../machines/bootstrap.sh ../../libexec/inventory.sh ]
  ''
    mkdir -p -- "$TMPDIR/lab/var/nix/bin"
    cp -r -- ./machines ./libexec "$TMPDIR/lab/"
    cd -- "$TMPDIR/lab"
    ln -sT -- ${installer} ./var/nix/bin/nixos-anywhere
    printf '%s\n' '{"spot":null,"lil":{"host":"192.0.2.2","user":"admin"}}' > ./inventory.json

    ssh() {
      printf '%s@%s\n' "''${@: -4:1}" "''${@: -2:1}" > ./target
      sed 's|/etc/os-release|./os-release|g' | bash -c "''${!#}"
    }
    sudo() {
      printf '%s\n' "$*" >> ./apt
      return "''${APT_STATUS:-0}"
    }
    export -f ssh sudo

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
    [[ ! -e ./target ]]
    printf '%s\n' ID=ubuntu > ./os-release
    if APT_STATUS=1 bash ./machines/bootstrap.sh spot <<< yes; then
      exit 1
    fi
    [[ ! -e ./install ]]
    for MACHINE in spot lil; do
      : > ./apt
      TARGET=root@spot
      if [[ $MACHINE == lil ]]; then
        TARGET=admin@192.0.2.2
        printf '%s\n' ID=debian ID_LIKE=ubuntu > ./os-release
      fi
      DIR="$PWD/var/bootstrap/$MACHINE"
      HARDWARE="$DIR/hardware-configuration.nix"
      bash ./machines/bootstrap.sh "$MACHINE" <<< yes
      [[ $(< ./target) == "$TARGET" ]]
      if [[ $MACHINE == spot ]]; then
        printf '%s\n' '-- apt-get update' '-- apt-get install --yes -- nix-bin nix-setup-systemd' | diff -u -- ./apt -
      else
        [[ ! -s ./apt ]]
      fi
      cmp -- ./keys "$DIR/extra/root/.ssh/authorized_keys"
      EXPECTED=(
        "$PWD/var"
        --flake ".#$MACHINE"
        --target-host "$TARGET"
        --build-on remote
        --copy-host-keys
        --extra-files "$DIR/extra"
        --generate-hardware-config nixos-generate-config "$HARDWARE"
        --option nix-path "bootstrap-hardware=$HARDWARE"
        --option pure-eval false
      )
      printf '%s\n' "''${EXPECTED[@]}" | diff -u -- ./install -
    done
    printf '%s\n' 'ID="ubuntu"' > ./os-release
    nix() { return 0; }
    export -f nix
    bash ./machines/bootstrap.sh spot <<< yes
    [[ ! -s ./apt ]]
  ''
