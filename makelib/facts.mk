.PHONY: facts example

example: .facts/-.env .WAIT facts

.facts/-.env: $(shell shopt -u failglob; printf -- '%s ' {packages,layers,machines}/**/examples/*.env)
	sed -E -n -e '/^(ENV|SEC)_/p' -- $^ > '$@'

MACHINE ?=

INVENTORY := ./inventory.json
SH_ENV    := $(VAR)/nix/share/sh/libexec/env.sh

$(SH_ENV): | $(VAR)/nix

FACT_MACHINES := $(shell ./libexec/inventory.sh --action ls --inventory '$(INVENTORY)')

facts: $(INVENTORY)
$(INVENTORY): | ./libexec/inventory.sh
	'$|' --action gen --inventory '$(INVENTORY)'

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

$(TMP)/machines/$1/mach.sec: ./libexec/inventory.sh ./libexec/facts.sh $(wildcard .facts/$1.json .facts/$1.env .facts/$1.sec.json .facts/$1.sec) $(SH_ENV) $(INVENTORY) | $(TMP)/machines/$1
	umask 077
	{
	  ./libexec/facts.sh '$1' '.facts/$1.json' '.facts/$1.env' '.facts/$1.sec.json' '.facts/$1.sec'
	  $(if $(filter $1,$(FACT_MACHINES)),'$$<' --action env --inventory '$(INVENTORY)' --machine '$1' -- '$(SH_ENV)')
	} >'$$@'

$(TMP)/machines/$1/mach.env: $(TMP)/machines/$1/mach.sec
	sed -E --quiet -e '/^ENV_/p' -- '$$<' >'$$@'

facts: $(TMP)/machines/$1/mach.nix
$(TMP)/machines/$1/mach.nix: $(TMP)/machines/$1/mach.env
	LINE="$$$$(sed -E -n -e '/^ENV_HARDWARE_NIX=/p' -- '$$<')"
	source -- /dev/stdin <<< "$$$$LINE"
	printf -- '%s\n' "$$$${ENV_HARDWARE_NIX:-}" >'$$@'
endef

$(foreach machine,$(MACHINE),$(eval $(call FACT_TEMPLATE,$(machine))))
