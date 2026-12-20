.PHONY: dev test test.node test.firefox test.ruby test.nix test.setup-crypto build s3 push pull iam cost cpu

dev: .codex/config.toml
.codex/config.toml: .codex/config.tpl.toml .facts/mcp.env
	set -a
	source -- .facts/mcp.env
	set +a
	envsubst < '$<' > '$@'

test: test.node test.firefox test.ruby test.nix

test.node test.firefox: export PATH := $(abspath $(BIN)):$(PATH)
test.node: $(BIN) node_modules/.package-lock.json
	npm test

test.firefox: $(BIN)
	export -- LD_LIBRARY_PATH='$(abspath $(VAR)/nix/lib/ffmpeg)'
	export -- PLAYWRIGHT_BROWSERS_PATH='$(abspath $(VAR)/nix/share/playwright)'
	node tests/media-player/firefox.integration.ts

test.ruby: $(BIN)
	'$</ruby' -e 'Dir["tests/**/*_test.rb"].each { |file| require_relative file }'

test.nix:
	nix build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --print-build-logs -- '.#.t.all'

test.setup-crypto:
	gpg --batch --passphrase '' --quick-generate-key ci default default 1d

build: ./docker/nixos.Dockerfile
	docker buildx build --output=type=cacheonly --progress=plain --tag 'ci' --file '$<' -- .

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
