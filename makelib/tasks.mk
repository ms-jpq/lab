.PHONY: dev test test.node test.firefox test.powerdns test.nix test.setup-crypto build s3 push pull iam cost cpu

dev: .codex/config.toml
.codex/config.toml: .codex/config.tpl.toml .facts/mcp.env
	set -a
	source -- .facts/mcp.env
	set +a
	envsubst < '$<' > '$@'

test test.nix: SUITES := all
test.node: SUITES := media-player.unit nginx.gateway
test.firefox: SUITES := media-player.firefox
test.powerdns: SUITES := powerdns.filter

test test.node test.firefox test.powerdns test.nix:
	nix build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --print-build-logs -- $(addprefix .\#.t.,$(SUITES))

test.setup-crypto:
	gpg --batch --passphrase '' --quick-generate-key ci default default 1d

build: ./docker/nixos.Dockerfile
	docker buildx build --output=type=cacheonly --progress=plain --tag 'ci' --file '$<' -- .

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
