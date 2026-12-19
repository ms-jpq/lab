.PHONY: local .force

LOCAL_TARGETS := $(patsubst %,$(TMP)/machines/%/fs,$(MACHINE))
local: $(LOCAL_TARGETS)

$(LOCAL_TARGETS): $(TMP)/machines/%/fs: $(VAR)/tmp/machines/%/mach.env $(VAR)/tmp/machines/%/mach.sec .force | $(BIN)
	export -- PATH="$(abspath $(BIN)):$$PATH"
	TREE="$$(nix-build --no-out-link --argstr machine '$*' --arg facts '$<' -- ./build.nix)"

	rm -fr -- '$@'
	rsync --mkpath --recursive --links --perms --chmod=Du+w -- "$$TREE/" '$@/'
	./libexec/render.sh m8 'machines/$*' '$@' '$(<D)/mach.sec'
