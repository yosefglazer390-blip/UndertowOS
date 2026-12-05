# Undertow build
#   make assets   regenerate icons, wallpaper and theme SVGs (needs Pillow + rsvg-convert)
#   make check    check every package name exists (runs automatically before iso)
#   make iso      build the live ISO (Debian 13 host, needs root + live-build)
#   make theme    try the theme on your current Debian/Plasma desktop
#   make test     boot the ISO in QEMU
#   make clean    remove build output

ISO := undertow-amd64.hybrid.iso

.PHONY: assets check iso theme test clean

assets:
	python3 tools/gen-theme-svgs.py
	python3 tools/make-assets.py
	python3 tools/make-wallpapers.py
	python3 tools/make-sounds.py

check:
	sudo apt-get update -qq
	sh tools/check-packages.sh

iso: check
	chmod +x auto/* config/hooks/normal/*.hook.* config/includes.chroot/usr/lib/veil/*
	sudo lb clean
	lb config
	sudo lb build 2>&1 | tee build.log

theme:
	sh tools/install-theme.sh

test:
	qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 -vga virtio -display gtk,gl=on \
	  -cdrom $(ISO) -boot d

clean:
	sudo lb clean --purge
	rm -f build.log
