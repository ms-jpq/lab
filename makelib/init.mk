.PHONY: init

init: $(BIN)

$(BIN): | $(VAR)/nix
$(VAR)/nix: shell.nix | $(VAR)
	$${NIX_BUILD:-nix-build} --attr nix --out-link '$@' -- '$<'

./.venv/bin: pyproject.toml | $(BIN)
	'$|/python3' -m venv -- './.venv'
	'$|/taplo' get --output-format json < '$<' | '$|/jq' -r '.project | .dependencies[]?, .["optional-dependencies"][]?[]' | '$@/python3' -m pip install --upgrade -r /dev/stdin
	touch -c -- '$@'

node_modules/.package-lock.json: package.json
	npm install --ignore-scripts --no-package-lock
