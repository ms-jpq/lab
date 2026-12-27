{ pkgs, run, ... }:
let
  sync = pkgs.writeShellScript "sync" ''
    printf '%s\n' "$@" >> "$1.args"
    [[ $1 != spot ]]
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
    printf '%s\n' "$NAME" "./var/tmp/$NAME-build" "./var/tmp/$NAME-dist" | diff -u -- "$NAME.args" -
  done

  bash ./main.sh --k8s --machine rex >stdout 2>stderr
  [[ ! -s stdout ]]
  grep -Fxq '✅ rex' stderr
  STATUS=0
  bash ./main.sh --k8s --machine invalid --diff >stdout 2>stderr || STATUS=$?
  [[ $STATUS == 2 && ! -e invalid.args ]]
''
