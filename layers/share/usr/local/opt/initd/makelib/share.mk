.PHONY: iscsi clobber.samba clobber.iscsi

all: iscsi

CLOBBER.FS += /etc/exports.d/* /etc/nfs.conf.d/* /etc/local/samba/host.conf /var/lib/local/samba/usershares
CLOBBER.ISCSI := /etc/target /etc/iscsi/nodes /etc/iscsi/send_targets
CLOBBER.FS += $(CLOBBER.ISCSI)

USER_SHARES := /var/lib/samba/usershares

iscsi: /etc/target/saveconfig.json
/etc/target/saveconfig.json: | pkg._
	sudo --preserve-env -- /etc/local/iscsi/libexec/share.sh

clobber.iscsi:
	sudo --preserve-env -- /etc/local/iscsi/libexec/unshare.sh
	sudo -- rm -v -fr -- $(CLOBBER.ISCSI)

clobber.samba:
	sudo rm -v -fr -- '$(USER_SHARES)'
