MAKEFLAGS += --check-symlink-times
MAKEFLAGS += --jobs
MAKEFLAGS += --no-builtin-rules
MAKEFLAGS += --no-builtin-variables
MAKEFLAGS += --shuffle
MAKEFLAGS += --warn-undefined-variables
SHELL := bash
.DELETE_ON_ERROR:
.ONESHELL:
.SHELLFLAGS := --norc --noprofile -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar -c

.DEFAULT_GOAL := init

.PHONY: clean clobber

clean:
	shopt -u failglob
	rm -v -rf -- '$(TMP)' package-lock.json

clobber: clean
	shopt -u failglob
	rm -v -rf -- '$(VAR)' ./.venv/ ./node_modules/ ./terraform/*/.terraform


VAR := ./var
DIF := $(VAR)/diff
BIN := $(VAR)/nix/bin
DEV := $(VAR)/dev/bin

ifeq ($(origin DIFF), command line)
TMP := $(DIF)
else
TMP := $(VAR)/tmp
endif

$(VAR):
	mkdir -v -p -- '$@'

$(TMP): | $(VAR)
	mkdir -v -p -- '$@'


include makelib/*.mk
