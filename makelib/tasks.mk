.PHONY: dev test test.host build s3 push pull iam cost cpu

dev: .codex/config.toml
.codex/config.toml: .codex/config.tpl.toml .facts/mcp.env
	set -a
	source -- .facts/mcp.env
	set +a
	envsubst < '$<' > '$@'

test: $(BIN)
	'$</npm' run test

test.host: $(TMP)/machines/-/fs/etc/local/nix
	rsync --mkpath --recursive --links --perms --delete -- '$</' '$(TMP)/host/etc/local/nix/'
	nix-build --extra-experimental-features flakes --no-out-link '$(TMP)/host/etc/local/nix'

build: ./docker/nixos.Dockerfile
	docker buildx build --output=type=cacheonly --progress=plain --tag 'lab' --file '$<' -- .

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
