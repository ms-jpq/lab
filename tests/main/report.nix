{ pkgs, run, ... }:
let
  sync = pkgs.writeShellScript "sync" ''
    printf -- '%s\n' "$@" >> "$1.args"
    [[ $1 != spot ]]
  '';
  inventory = pkgs.writeShellScript "inventory" ''
    printf -- '%s\n' "$@" > "$2.exec"
  '';
in
run "main-report" [ pkgs.getopt ] [ ../../main.sh ] ''
  mkdir -p -- "$TMPDIR/lab/k8s/libexec"
  cp -- main.sh "$TMPDIR/lab/"
  cd -- "$TMPDIR/lab"
  ln -s -- ${sync} k8s/libexec/sync.sh

  STATUS=0
  bash ./main.sh -k -m rover -m spot -m lassie >stdout 2>stderr || STATUS=$?
  [[ $STATUS == 123 && ! -s stdout ]]
  printf -- '%s\n' '✅ rover' '❌ spot' '✅ lassie' >expected
  tail -n 3 stderr | diff -u -- expected -
  for NAME in rover spot lassie; do
    diff -u -- "$NAME.args" - <<< "$NAME"
  done

  bash ./main.sh --k8s --machine rex >stdout 2>stderr
  [[ ! -s stdout ]]
  grep -Fxq '✅ rex' stderr
  STATUS=0
  bash ./main.sh --k8s --machine invalid --diff >stdout 2>stderr || STATUS=$?
  [[ $STATUS == 2 && ! -e invalid.args ]]

  mkdir -p -- libexec machines/{rover,lassie}
  touch -- machines/{rover,lassie}/default.nix
  ln -s -- ${inventory} libexec/inventory.sh
  bash ./main.sh --exec -m rover -m lassie -- echo '@MACHINE@' 'two words' >stdout 2>stderr
  for NAME in rover lassie; do
    printf -- '%s\n' --machine "$NAME" --action exec -- -c "'echo' '@MACHINE@' 'two words'" | diff -u -- "$NAME.exec" -
    grep -Fxq -- "✅ $NAME" stderr
  done
''
