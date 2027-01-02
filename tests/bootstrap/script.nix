{ pkgs, run, ... }:
let
  installer = pkgs.writeShellScript "nixos-anywhere" ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    printf '%s\n' "$GIT_CEILING_DIRECTORIES" "$@" > ./install
    exit "''${INSTALL_STATUS:-0}"
  '';
in
run "bootstrap-script" [ pkgs.openssh pkgs.diffutils ] [ ../../machines/bootstrap.sh ] ''
  mkdir -p -- "$TMPDIR/lab"/{machines,var/nix/bin}
  cp -- ./machines/bootstrap.sh "$TMPDIR/lab/machines/"
  cd -- "$TMPDIR/lab"
  ln -sT -- ${installer} ./var/nix/bin/nixos-anywhere
  export -- HOME="$TMPDIR/home"
  mkdir -p -- "$HOME/.ssh"
  KEY="$HOME/.ssh/id_mldsa44_ed25519"

  for ANSWER in no y yes YES ""; do
    STATUS=0
    bash ./machines/bootstrap.sh spot <<< "$ANSWER" || STATUS=$?
    [[ $STATUS == 130 && ! -e ./var/bootstrap && ! -e ./install ]]
  done

  for KEYS in "" invalid; do
    printf '%s\n' "$KEYS" > "$KEY.pub"
    if bash ./machines/bootstrap.sh spot <<< ✅; then
      exit 1
    fi
    [[ ! -e ./install ]]
  done

  ssh-keygen -q -t mldsa44-ed25519 -N "" -f "$KEY"
  STATUS=0
  INSTALL_STATUS=1 bash ./machines/bootstrap.sh spot <<< ✅ > ./log || STATUS=$?
  [[ $STATUS == 1 ]]
  ! grep -Fq './main.sh --secrets' ./log || exit 1
  for MACHINE in spot lil; do
    DIR="$PWD/var/bootstrap/$MACHINE"
    HARDWARE="$DIR/hardware-configuration.nix"
    bash ./machines/bootstrap.sh "$MACHINE" <<< ✅ > ./log
    grep -Fxq "./main.sh --secrets --machine ''${MACHINE@Q}" ./log
    cmp -- "$KEY.pub" "$DIR/extra/root/.ssh/authorized_keys"
    EXPECTED=(
      "$PWD/var"
      --flake ".#$MACHINE"
      --target-host "root@$MACHINE"
      --build-on remote
      --extra-files "$DIR/extra"
      --generate-hardware-config nixos-generate-config "$HARDWARE"
      --option nix-path "bootstrap-hardware=$HARDWARE"
      --option pure-eval false
    )
    printf '%s\n' "''${EXPECTED[@]}" | diff -u -- ./install -
  done
''
