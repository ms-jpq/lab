.PHONY: fmt systemd-fmt shfmt black prettier nginx taplo terraform-fmt nixfmt

fmt: systemd-fmt shfmt black prettier nginx taplo terraform-fmt nixfmt

systemd-fmt: $(VAR)/dev/share/sh
	export -- SYSTEMD_FMT_IGNORE
	SYSTEMD_FMT_IGNORE="$$(git ls-files -- '*/services/*.service')"
	'$</layers/posix/home/.local/bin/systemd-fmt.sh' packages/*/etc machines

shfmt: $(DEV)
	git ls-files --deduplicate -z -- '*.sh' | xargs -r -0 -- '$</shfmt' --write --simplify --binary-next-line --space-redirects --indent 2 --

black: $(DEV)
	git ls-files --deduplicate -z -- '*.py' | xargs -r -0 -- '$</ssort' --
	git ls-files --deduplicate -z -- '*.py' '*.pyi' | xargs -r -0 -- '$</isort' --profile=black --
	git ls-files --deduplicate -z -- '*.py' '*.pyi' | xargs -r -0 -- '$</black' --

prettier: $(DEV)
	'$</prettier' --cache --write -- .

nginx: $(DEV) node_modules/.package-lock.json
	'$</prettier' --cache --write --tab-width 2 --plugin prettier-plugin-nginx -- '**/*.nginx'

taplo: $(DEV)
	git ls-files --deduplicate -z -- '*.toml' ':(exclude)*.m4.toml' | xargs -r -0 -- '$</taplo' format --

terraform-fmt: $(DEV)
	git ls-files --deduplicate -z -- '*.tf' | xargs -r -0 -- '$</tofu' fmt --write --

nixfmt: $(DEV)
	git ls-files --deduplicate -z -- '*.nix' | xargs -r -0 -- '$</nixfmt' --
