.PHONY: dev test test.node test.firefox test.powerdns test.nix s3 push pull iam cost cpu

dev: .codex/config.toml
.codex/config.toml: .codex/config.tpl.toml .facts/machines/mcp.env | $(BIN)
	'$|/denv' -- .facts/machines/mcp.env envsubst < '$<' > '$@'

test test.nix: SUITES := all
test.node: SUITES := media-player.unit nginx.gateway
test.firefox: SUITES := media-player.firefox
test.powerdns: SUITES := powerdns.filter

test test.node test.firefox test.powerdns test.nix: flake.lock
	$(NIX) build --impure --reference-lock-file '$<' --no-link --print-build-logs -- $(addprefix .\#.t.,$(SUITES))

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
