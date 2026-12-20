.PHONY: facts example secrets.mtls

example: .encrypted/-.env.asc

.encrypted/-.env.asc: export LOCAL := 1
.encrypted/-.env.asc: | .facts/-.env

.facts/-.env: $(shell shopt -u failglob; printf -- '%s ' {packages,layers,machines}/**/examples/*.env)
	sed -E -n -e '/^(ENV|SEC)_/p' -- $^ > '$@'

MACHINE ?=

FACT_TARGETS := $(patsubst machines/%/default.nix,.encrypted/%.env.asc,$(wildcard machines/*/default.nix))
facts: $(if $(MACHINE),$(patsubst %,.encrypted/%.env.asc,$(MACHINE)),$(FACT_TARGETS))

$(FACT_TARGETS): .encrypted/%.env.asc: | $(BIN) inventory.json
	export -- PATH="$(abspath $(BIN)):$$PATH"
	./libexec/facts.sh '$*' > /dev/null

inventory.json: | ./libexec/inventory.sh
	'$|' --action gen --inventory '$@'

$(TMP)/machines/%:
	mkdir -p -- '$@'
	chmod go-rwx -- '$@'

secrets.mtls: .encrypted/mtls.ca.pem.asc

.encrypted/mtls.ca.pem.asc: | $(BIN)
	export -- PATH="$(abspath $(BIN)):$$PATH"
	WORK="$$(mktemp -d)"
	trap 'rm -fr -- "$$WORK"' EXIT
	./packages/local-certs/bin/local-cert.sh --mode ca --name lab --cert "$$WORK/ca.crt" --key "$$WORK/ca.key" --pem /dev/stdout | gpg --batch --default-recipient-self --armor --encrypt > '$@'

define FACT_TEMPLATE
$(TMP)/machines/$1/mach.sec: .encrypted/$1.env.asc | $(TMP)/machines/$1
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
