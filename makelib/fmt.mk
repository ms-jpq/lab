.PHONY: fmt systemd-fmt shfmt black prettier nginx taplo terraform-fmt nixfmt

fmt: systemd-fmt shfmt black prettier nginx taplo terraform-fmt nixfmt

systemd-fmt: $(VAR)/nix/share/sh
	export -- SYSTEMD_FMT_IGNORE
	SYSTEMD_FMT_IGNORE="$$(git ls-files -- '*/services/*.service')"
	'$</layers/posix/home/.local/bin/systemd-fmt.sh' packages/*/etc machines

shfmt: $(BIN)
	git ls-files --deduplicate -z -- '*.sh' | xargs -r -0 -- '$</shfmt' --write --simplify --binary-next-line --space-redirects --indent 2 --

black: $(BIN)
	'$</ssort' -- .
	git ls-files --deduplicate -z -- '*.py' '*.pyi' | xargs -r -0 -- '$</isort' --profile=black --
	'$</black' --extend-exclude pack -- .

prettier: $(BIN)
	'$</prettier' --cache --write -- .

nginx: $(BIN) node_modules/.package-lock.json
	'$</prettier' --cache --write --tab-width 2 --plugin prettier-plugin-nginx -- '**/*.nginx'

taplo: $(BIN)
	git ls-files --deduplicate -z -- '*.toml' ':(exclude)*.m4.toml' | xargs -r -0 -- '$</taplo' format --

terraform-fmt: $(BIN)
	git ls-files --deduplicate -z -- '*.tf' | xargs -r -0 -- '$</tofu' fmt --write --

nixfmt: $(BIN)
	git ls-files --deduplicate -z -- '*.nix' | xargs -r -0 -- '$</nixfmt' --
