.PHONY: local .force

LOCAL_TARGETS := $(patsubst %,$(TMP)/machines/%/fs,$(MACHINE))
local: $(LOCAL_TARGETS)

$(LOCAL_TARGETS): $(TMP)/machines/%/fs: .force | $(BIN) $(VAR)/tmp/machines/%/mach.env $(VAR)/tmp/machines/%/mach.sec $(VAR)/tmp/machines/%/mach.nix .facts/%.pem
	export -- PATH="$(abspath $(BIN)):$$PATH"
	TREE="$$(nix-build --no-out-link --argstr machine '$*' --arg facts '$(VAR)/tmp/machines/$*/mach.env' -- ./build.local.nix)"

	rm -fr -- '$@'
	rsync --mkpath --recursive --links --perms --chmod=Du+w -- "$$TREE/" '$@/'
	ENV_SSH_PUBKEY="$$(sed -n -E "s/^ENV_SSH_PUBKEY='?([^']*)'?$$/\1/p" -- '$(VAR)/tmp/machines/$*/mach.env' | tail -n 1)"
	export -- ENV_SSH_PUBKEY
	./libexec/render.sh m8 'machines/$*' '$@' '$(VAR)/tmp/machines/$*/mach.sec'
