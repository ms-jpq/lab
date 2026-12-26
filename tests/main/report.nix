{ pkgs, run, ... }:
let
  sync = pkgs.writeShellScript "sync" ''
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
''
