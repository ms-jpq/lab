.PHONY: init

NIX := $(if $(filter linux%,$(shell printf -- '%s' "$$OSTYPE")),sudo -- )nix

init: $(VAR)/nix

$(BIN) $(VAR)/nix/share/sh: | $(VAR)/nix
$(VAR)/nix: flake.nix | $(VAR)
	$(NIX) build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --profile '$@' -- .
	$(NIX)-env --profile '$@' --delete-generations +2

./.venv/bin: pyproject.toml | $(BIN)
	'$|/python3' -m venv -- './.venv'
	'$|/taplo' get --output-format json < '$<' | '$|/jq' -r '.project | .dependencies[]?, .["optional-dependencies"][]?[]' | '$@/python3' -m pip install --upgrade -r /dev/stdin
	touch -c -- '$@'

node_modules/.package-lock.json: package.json
	npm install --ignore-scripts --no-package-lock
