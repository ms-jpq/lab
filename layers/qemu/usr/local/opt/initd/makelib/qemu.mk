.PHONY: qemu.pull clobber.qemu

QEMU_IMG := $(CACHE)/qemu/cloud.img/raw

pull: qemu.pull

clobber.qemu:
	shopt -u failglob
	sudo -- /usr/local/libexec/fs-dealloc.sh $(QEMU_IMG) $(CACHE)
	sudo -- rm -v -rf -- $(CACHE)/qemu/*

qemu.pull: $(QEMU_IMG)
$(QEMU_IMG): /etc/local/nixos-guest/disk.raw
	sudo -- /etc/local/qemu/libexec/cloudimg-etl.sh '$<' '$@'


VIRTIO_WIN_IMG := https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso
qemu.pull: $(CACHE)/qemu/$(notdir $(VIRTIO_WIN_IMG))
$(CACHE)/qemu/$(notdir $(VIRTIO_WIN_IMG)):
	sudo -- $(CURL) --output '$@' -- '$(VIRTIO_WIN_IMG)'
