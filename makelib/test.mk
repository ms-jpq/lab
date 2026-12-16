.PHONY: test

test: $(BIN)
	'$</npm' run test
