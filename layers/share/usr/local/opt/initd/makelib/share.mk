.PHONY: iscsi clobber.iscsi

all: iscsi

CLOBBER.FS += /etc/exports.d/* /etc/nfs.conf.d/*
CLOBBER.ISCSI := /etc/target /etc/iscsi/nodes /etc/iscsi/send_targets
CLOBBER.FS += $(CLOBBER.ISCSI)

iscsi: /etc/target/saveconfig.json
/etc/target/saveconfig.json: | pkg._
	sudo --preserve-env -- /etc/local/iscsi/libexec/share.sh

clobber.iscsi:
	sudo --preserve-env -- /etc/local/iscsi/libexec/unshare.sh
	sudo -- rm -v -fr -- $(CLOBBER.ISCSI)
