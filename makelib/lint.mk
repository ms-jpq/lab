.PHONY: lint mypy shellcheck hadolint tflint tsc

lint: mypy shellcheck hadolint tsc

mypy: $(DEV) | ./.venv/bin
	git ls-files --deduplicate -z -- '*.py' | xargs -r -0 -- '$</mypy' --python-executable '$|/python3' --

shellcheck: $(DEV)
	git ls-files --deduplicate -z -- '*.sh' | xargs -r -0 -- '$</shellcheck' --

hadolint: $(DEV)
	git ls-files --deduplicate -z -- '*Dockerfile' | xargs -r -0 -- '$</hadolint' --

tflint: $(DEV)
	'$</tflint' --init --chdir=./terraform/bootstrap
	printf -- '%s\0' ./terraform/*/ | xargs -r -0 -n 1 -P 0 -- '$</tflint' --chdir

tsc: $(DEV) node_modules/.package-lock.json
	'$</tsc' --noEmit
