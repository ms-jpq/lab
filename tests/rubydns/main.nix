{ pkgs, run, ... }:
run "rubydns" [ pkgs.ruby ] [ ../../packages/vb/etc/local/vb/rubydns ./main_test.rb ] ''
  ruby tests/rubydns/main_test.rb
''
