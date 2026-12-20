.PHONY: facts example

example: .secrets/-.env.gpg

.secrets/-.env.gpg: export LOCAL := 1
.secrets/-.env.gpg: | .facts/-.env

.facts/-.env: $(shell shopt -u failglob; printf -- '%s ' {packages,layers,machines}/**/examples/*.env)
	sed -E -n -e '/^(ENV|SEC)_/p' -- $^ > '$@'

MACHINE ?=

FACT_TARGETS := $(patsubst machines/%/build.local.nix,.secrets/%.env.gpg,$(wildcard machines/*/build.local.nix))
facts: $(if $(MACHINE),$(patsubst %,.secrets/%.env.gpg,$(MACHINE)),$(FACT_TARGETS))

$(FACT_TARGETS): .secrets/%.env.gpg: | $(BIN) inventory.json
	export -- PATH="$(abspath $(BIN)):$$PATH"
	./libexec/facts.sh '$*' > /dev/null

inventory.json: | ./libexec/inventory.sh
	'$|' --action gen --inventory '$@'

$(TMP)/machines/%:
	mkdir -p -- '$@'
	chmod go-rwx -- '$@'

.facts/mtls.ca.crt .facts/mtls.ca.key &: | $(BIN)
	export -- PATH="$(abspath $(BIN)):$$PATH"
	./libexec/local-cert.sh --mode ca --name lab --cert .facts/mtls.ca.crt --key .facts/mtls.ca.key

define FACT_TEMPLATE
.facts/$1.pem: .facts/mtls.ca.crt .facts/mtls.ca.key | $(BIN)
	export -- PATH="$(abspath $(BIN)):$$$$PATH"
	WORK="$$$$(mktemp -d)"
	trap 'rm -fr -- "$$$$WORK"' EXIT
	./libexec/local-cert.sh --mode peer --name '$1.home.arpa' --ca-cert .facts/mtls.ca.crt --ca-key .facts/mtls.ca.key --cert "$$$$WORK/peer.crt" --key "$$$$WORK/peer.key" --pem '$$@'

$(TMP)/machines/$1/mach.sec: .secrets/$1.env.gpg | $(TMP)/machines/$1
	export -- PATH="$(abspath $(BIN)):$$$$PATH"
	umask 077
	./libexec/facts.sh '$1' >'$$@'

$(TMP)/machines/$1/mach.env: $(TMP)/machines/$1/mach.sec
	sed -E --quiet -e '/^ENV_/p' -- '$$<' >'$$@'

$(TMP)/machines/$1/mach.nix: $(TMP)/machines/$1/mach.env
	LINE="$$$$(sed -E -n -e '/^ENV_HARDWARE_NIX=/p' -- '$$<')"
	source -- /dev/stdin <<< "$$$$LINE"
	printf -- '%s\n' "$$$${ENV_HARDWARE_NIX:-}" >'$$@'
endef

$(foreach machine,$(MACHINE),$(eval $(call FACT_TEMPLATE,$(machine))))
