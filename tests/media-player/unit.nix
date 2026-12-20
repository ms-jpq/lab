{ pkgs, run, ... }:
run "media-player"
  [ pkgs.nodejs pkgs.typescript ]
  [
    ../../package.json
    ../../packages/media-player/lib/libexec/media/player
    (pkgs.lib.fileset.fileFilter (file: file.hasExt "ts" && file.name != "firefox.integration.ts") ./.)
  ]
  ''
    node --test --test-concurrency="$(nproc)" tests/media-player/*.test.ts
  ''
