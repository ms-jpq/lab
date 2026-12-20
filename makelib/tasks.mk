.PHONY: dev test test.setup-crypto build s3 push pull iam cost cpu

dev: .codex/config.toml
.codex/config.toml: .codex/config.tpl.toml .facts/mcp.env
	set -a
	source -- .facts/mcp.env
	set +a
	envsubst < '$<' > '$@'

test: $(BIN)
	'$</npm' run test

test.setup-crypto:
	gpg --batch --passphrase '' --quick-generate-key ci default default 1d

build: ./docker/nixos.Dockerfile
	docker buildx build --output=type=cacheonly --progress=plain --tag 'ci' --file '$<' -- .

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
