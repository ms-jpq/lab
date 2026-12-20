.PHONY: init init.dev

NIX := $(if $(filter linux%,$(shell printf -- '%s' "$$OSTYPE")),sudo -- )nix

init: $(VAR)/nix
init.dev: $(VAR)/dev

$(BIN) $(VAR)/nix/share/sh: | $(VAR)/nix
$(DEV) $(VAR)/dev/share/sh: | $(VAR)/dev

$(VAR)/nix $(VAR)/dev: flake.nix | $(VAR)
	$(NIX) build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --profile '$@' -- '$(if $(filter dev,$(@F)),.#dev,.)'
	$(NIX)-env --profile '$@' --delete-generations +2

./.venv/bin: pyproject.toml | $(DEV)
	'$|/python3' -m venv -- './.venv'
	'$|/taplo' get --output-format json < '$<' | '$|/jq' -r '.project | .dependencies[]?, .["optional-dependencies"][]?[]' | '$@/python3' -m pip install --upgrade -r /dev/stdin
	touch -c -- '$@'

node_modules/.package-lock.json: package.json | $(DEV)
	'$|/npm' install --ignore-scripts --no-package-lock
