.PHONY: local

local: compile .WAIT $(foreach machine,$(MACHINES),$(TMP)/$(machine)/fs)

e :=
s := ,
sp := $(e) $(e)

M4 := ./libexec/m4.sh ./packages/unix/bin/m4.sh $(shell printf -- '%s ' ./packages/unix/share/m4/*.m4)

define LOCAL_CLEAN_TEMPLATE
.PHONY: clean.$(notdir $1)
clean.$(notdir $1):
	rm -v -rf -- '$(TMP)/$1' '$(DIF)/$1'
endef

$(foreach machine,$(ALL_MACHINES),$(eval $(call LOCAL_CLEAN_TEMPLATE,$(machine))))


define LOCAL_D_TEMPLATE
$(TMP)/$1/$(patsubst $1/%,layers/__/%,$2)/: | $(TMP)/$1/$(dir $(patsubst $1/%,layers/__/%,$2))
	mkdir -p -- '$$@'
endef


define LOCAL_F_TEMPLATE
LOCAL.$1.F := $(TMP)/$1/$(dir $(patsubst $1/%,layers/__/%,$2))$(patsubst !%,%,$(subst .m4.,.,$(notdir $2)))
LOCAL.$1.FF := $(TMP)/$1/$(dir $(patsubst $1/%,layers/__/%,$2))
LOCALS.$1 += $$(LOCAL.$1.F)

ifeq (.m4,$(suffix $(basename $2)))
$$(LOCAL.$1.F): $2 $(M4) $(TMP)/$1/facts.env | $$(LOCAL.$1.FF)
	./libexec/m4.sh '$$<' '$$@' '$(TMP)/$1/facts.env'
else
$$(LOCAL.$1.F): $2 | $$(LOCAL.$1.FF)
ifeq (!,$(findstring !,$2))
	cp -f -- '$$<' '$$@'
else
ifeq (.pin,$(notdir $2))
	chmod +t '$$(@D)'
endif
	cp -P -f -- '$$<' '$$@'
endif
endif
endef


define LOCAL_L_TEMPLATE
LOCAL.$1.L := $(TMP)/$1/links/$(patsubst $1/%,layers/__/%,$2)
LOCALS.$1 += $$(LOCAL.$1.L)

$$(LOCAL.$1.L): | $(dir $(TMP)/$1/layers/_$2)
	ln -sTnf -- '$3' '$(TMP)/$1/layers/_$(patsubst $1/%,layers/__/%,$2)'
	mkdir -p -- '$$(@D)'
	printf -- '%s' '$3' >'$$@'
endef


define LOCAL_RL_TEMPLATE
LOCALS.$1 += $(TMP)/$1/layers/_/$3

$(VAR)/sh/$2: | $(VAR)/sh
$(TMP)/$1/layers/_/$3: $(VAR)/sh/$2
	mkdir -p -- '$$(@D)'
	cp -r -P -f -- '$$<' '$$@'
endef


define LOCAL_TEMPLATE
LOCALS.$1 :=

MACH.$1.DIRS := $(shell find {$1,$2} -type d)
MACH.$1.FILES := $(shell find {$1,$2} -type f,l)
MACH.$1.LINKS := $(shell shopt -u failglob && sed -E -e '/^#/d' -- /dev/null {$1,$2}/usr/local/opt/initd/links/*.txt | tr -s -- ' ' '!')
MACH.$1.REFS := $$(foreach dir,$$(MACH.$1.DIRS),$$(value REFS.$$(dir)))

MACH.$1.FACTS := $(FACTS) ./.facts/$(notdir $1).json ./.facts/$(notdir $1).env


$(TMP)/$1/./: | $(TMP)/$1
$(TMP)/$1: | $(TMP)
	mkdir -p -- '$$@'
$(TMP)/$1/layers/: | $(TMP)/$1
	mkdir -p -- '$$@'
$(TMP)/$1/layers/__/: | $(TMP)/$1/layers/
	mkdir -p -- '$$@'


$(TMP)/$1/facts.env: ./libexec/facts.sh $$(MACH.$1.FACTS) $(TMP)/$1/mach.env | $(TMP)/$1
	'$$<' '$(notdir $1)' $$(MACH.$1.FACTS) '$(TMP)/$1/mach.env' >'$$@'


$$(foreach layer,$$(MACH.$1.DIRS),$$(eval $$(call LOCAL_D_TEMPLATE,$1,$$(layer))))
$$(foreach layer,$$(MACH.$1.FILES),$$(eval $$(call LOCAL_F_TEMPLATE,$1,$$(layer))))
$$(foreach layer,$$(MACH.$1.LINKS),$$(eval $$(call LOCAL_L_TEMPLATE,$1,$$(firstword $$(subst !, ,$$(layer))),$$(lastword $$(subst !, ,$$(layer))))))
$$(foreach line,$$(MACH.$1.REFS),$$(eval $$(call LOCAL_RL_TEMPLATE,$1,$$(firstword $$(subst !, ,$$(line))),$$(lastword $$(subst !, ,$$(line))))))


$(TMP)/$1/fs: $(VAR)/sh/libexec/lsync.sh $$(LOCALS.$1) | $(VAR)/sh
	'$$<' '$$@' '$(TMP)/$1/layers'/*/
	find '$$@/usr/local/lib/systemd' '$$@/usr/local/opt' -type f -exec chmod g+r,o+r '{}' +
endef


$(foreach machine,$(MACHINES),$(eval $(call LOCAL_TEMPLATE,$(machine),layers/{$(subst $(sp),$(s),$(strip _ $(shell awk -- '/^\+ / && !seen[$$2]++ { print $$2 }' /dev/null $(machine)/usr/local/opt/initd/layers/*.txt)))})))
