.PHONY: init init.dev

NIX := nix --extra-experimental-features 'nix-command flakes'

init: $(VAR)/nix
init.dev: $(VAR)/dev

$(BIN) $(VAR)/nix/share/sh: | $(VAR)/nix
$(DEV) $(VAR)/dev/share/sh: | $(VAR)/dev

flake.lock: flake.nix
	$(NIX) flake lock --output-lock-file '$@'

$(VAR)/nix $(VAR)/dev: flake.lock flake.nix | $(VAR)
	$(NIX) build --impure --reference-lock-file '$<' --no-link --profile '$@' -- '$(if $(filter dev,$(@F)),.#dev,.)'
	nix-env --profile '$@' --delete-generations +2

./.venv/bin: pyproject.toml | $(DEV)
	'$|/python3' -m venv -- './.venv'
	'$|/taplo' get --output-format json < '$<' | '$|/jq' -r '.project | .dependencies[]?, .["optional-dependencies"][]?[]' | '$@/python3' -m pip install --upgrade -r /dev/stdin
	touch -c -- '$@'

node_modules/.package-lock.json: package.json | $(DEV)
	'$|/npm' install --ignore-scripts --no-package-lock
