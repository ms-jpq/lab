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

define FACT_TEMPLATE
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
	ASSIGNMENT="$$$$(sed -E -n -e '/^ENV_HARDWARE_NIX=/p' -- '$$<')"
	source -- /dev/stdin <<< "$$$$ASSIGNMENT"
	printf -- '%s\n' "$$$${ENV_HARDWARE_NIX:-}" >'$$@'
endef

$(foreach machine,$(MACHINE),$(eval $(call FACT_TEMPLATE,$(machine))))
