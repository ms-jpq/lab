define REFS.layers/_
layers/posix/home/.config/bat/config                                                           root/.config/bat/config
layers/posix/home/.config/bottom/bottom.toml                                                   root/.config/bottom/bottom.toml
layers/posix/home/.config/yazi/yazi.toml                                                       root/.config/yazi/yazi.toml
layers/posix/home/.local/libexec/hr.sh                                                         usr/local/libexec/hr.sh
layers/posix/home/.local/opt/initd/libexec/curl-unpack.sh                                      usr/local/opt/initd/libexec/curl-unpack.sh
layers/posix/home/.local/opt/initd/libexec/pkg.sh                                              usr/local/opt/initd/libexec/pkg.sh
layers/posix/home/.local/opt/qemu/cloud-init                                                   usr/local/opt/qemu/cloud-init
layers/posix/home/.local/opt/qemu/libexec/cloud-init.sh                                        usr/local/opt/qemu/libexec/cloud-init.sh
layers/posix/home/.local/opt/qemu/libexec/ip64alloc.sh                                         usr/local/opt/network/libexec/ip64alloc.sh
layers/posix/home/.local/opt/qemu/libexec/ip64alloc.sh                                         usr/local/opt/qemu/libexec/ip64alloc.sh
layers/posix/home/.local/opt/qemu/libexec/pprint.sh                                            usr/local/opt/qemu/libexec/pprint.sh
layers/ubuntu/root/etc/ssh/sshd_config.d/0-accept-env.conf                                     etc/ssh/sshd_config.d/0-accept-env.conf
layers/ubuntu/root/etc/ssh/sshd_config.d/0-security.conf                                       etc/ssh/sshd_config.d/0-security.conf
layers/ubuntu/root/usr/local/lib/sysctl.d/50-tcp-congestion.conf                               usr/local/lib/sysctl.d/50-tcp-congestion.conf
layers/ubuntu/root/usr/local/lib/systemd/resolved.conf.d/0-override.conf                       usr/local/lib/systemd/resolved.conf.d/0-override.conf
layers/ubuntu/root/usr/local/lib/systemd/system/systemd-tmpfiles-clean.timer.d/0-override.conf usr/local/lib/systemd/system/systemd-tmpfiles-clean.timer.d/0-override.conf
layers/ubuntu/root/usr/local/lib/systemd/timesyncd.conf.d/0-override.conf                      usr/local/lib/systemd/timesyncd.conf.d/0-override.conf
layers/ubuntu/root/usr/local/lib/systemd/user/systemd-tmpfiles-clean.timer.d/0-override.conf   usr/local/lib/systemd/user/systemd-tmpfiles-clean.timer.d/0-override.conf
zsh/iso/bin/c.sh                                                                               usr/local/bin/c.sh
endef
REFS.layers/_ := $(shell tr -s -- ' ' '!' <<<'$(REFS.layers/_)')

define REFS.layers/ubuntu
layers/ubuntu/home/.local/opt/initd/libexec/add-ppa.sh           usr/local/opt/initd/libexec/add-ppa.sh
layers/ubuntu/home/.local/opt/initd/makelib/motd.ubuntu.mk       usr/local/opt/initd/makelib/motd.mk
layers/ubuntu/home/.local/opt/initd/packages/rmfr.txt            usr/local/opt/initd/packages/rmfr.txt
layers/ubuntu/root/etc/apt/apt.conf.d/69dpkg-options.conf        etc/apt/apt.conf.d/69dpkg-options.conf
layers/ubuntu/root/etc/apt/apt.conf.d/69no-recommends.conf       etc/apt/apt.conf.d/69no-recommends.conf
layers/ubuntu/root/etc/apt/apt.conf.d/69unattended-upgrades.conf etc/apt/apt.conf.d/69unattended-upgrades.conf
layers/ubuntu/root/etc/apt/preferences.d/0-nosnap.pref           etc/apt/preferences.d/0-nosnap.pref
endef
REFS.layers/ubuntu := $(shell tr -s -- ' ' '!' <<<'$(REFS.layers/ubuntu)')
