{ pkgs, run, ... }:
let
  browsers = pkgs.playwright-driver.selectBrowsers {
    withChromium = false;
    withChromiumHeadlessShell = false;
    withWebkit = false;
    withFfmpeg = false;
  };
in
run "firefox"
  [ pkgs.nodejs pkgs.typescript pkgs.ffmpeg-headless ]
  [
    ../../package.json
    ../../packages/media-player/lib/libexec/media/player
    ../../packages/media-player/lib/libexec/media/templates
    ./firefox.integration.ts
  ]
  ''
    export HOME="$TMPDIR"
    export LD_LIBRARY_PATH="${pkgs.lib.makeLibraryPath [ pkgs.ffmpeg-headless ]}"
    export PLAYWRIGHT_BROWSERS_PATH="${browsers}"
    cd -- "$TMPDIR"
    cp -r -- "$src"/* .
    mkdir -p -- var/dev/lib
    ln -sT -- ${pkgs.playwright-driver} var/dev/lib/playwright
    node tests/media-player/firefox.integration.ts
  ''
