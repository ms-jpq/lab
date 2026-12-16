.PHONY: lint mypy shellcheck hadolint tflint tsc

lint: mypy shellcheck hadolint tsc

mypy: $(BIN) | ./.venv/bin
	git ls-files --deduplicate -z -- '*.py' | xargs -r -0 -- '$</mypy' --python-executable '$|/python3' --

shellcheck: $(BIN)
	git ls-files --deduplicate -z -- '*.sh' | xargs -r -0 -- '$</shellcheck' --

hadolint: $(BIN)
	git ls-files --deduplicate -z -- '*Dockerfile' | xargs -r -0 -- '$</hadolint' --

tflint: $(BIN)
	'$</tflint' --init --chdir=./terraform/bootstrap
	printf -- '%s\0' ./terraform/*/ | xargs -r -0 -n 1 -P 0 -- '$</tflint' --chdir

tsc: $(BIN) node_modules/.package-lock.json
	'$</tsc' --noEmit
