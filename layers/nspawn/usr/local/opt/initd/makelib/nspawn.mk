.PHONY: nspawn.pull clobber.nspawn

NSPAWN_IMG := $(CACHE)/nspawn/cloud.img

pull: nspawn.pull

clobber.nspawn:
	shopt -u failglob
	sudo -- /usr/local/libexec/fs-dealloc.sh $(NSPAWN_IMG) $(CACHE)
	sudo -- rm -v -rf -- $(CACHE)/nspawn/*

TARBUNTU := https://cloud-images.ubuntu.com/releases/$(VERSION_ID)/release/ubuntu-$(VERSION_ID)-server-cloudimg-$(GOARCH)-root.tar.xz

$(CACHE)/nspawn/cloudimg.tar.xz:
	sudo -- mkdir -v -p -- '$(@D)'
	sudo -- $(CURL) --output '$@' -- '$(TARBUNTU)'

nspawn.pull: $(NSPAWN_IMG)
$(NSPAWN_IMG): $(CACHE)/nspawn/cloudimg.tar.xz
	sudo -- /etc/local/nspawn/libexec/cloudimg-etl.sh '$<' '$@'
