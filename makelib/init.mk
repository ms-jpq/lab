.PHONY: init

init: $(BIN)

$(BIN): | $(VAR)/nix

$(VAR)/nix: shell.nix | $(VAR)
	$${NIX_BUILD:-nix-build} --attr nix --out-link '$@' -- '$<'

node_modules/.bin: package.json | $(BIN)
	'$|/npm' install --ignore-scripts --no-package-lock
	touch -c -- '$@'

$(VAR)/site-packages: pyproject.toml | $(BIN)
	'$|/taplo' get --output-format json < '$<' | '$|/jq' -r '.project | .dependencies[], .["optional-dependencies"].dev[]' | '$|/pip' install --upgrade --target '$@' -r /dev/stdin
