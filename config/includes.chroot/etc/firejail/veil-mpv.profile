# Undertow Guard: Lagoon Player's sound engine (mpv) in a sandbox.
# It can read your music anywhere, but can't change any file in your home folder,
# and can't see passwords, keys, browser data or other apps' settings.
noblacklist ${HOME}/.config/mpv
include disable-common.inc
include disable-devel.inc
include disable-exec.inc
include disable-programs.inc
read-only ${HOME}
caps.drop all
netfilter
nonewprivs
noroot
seccomp
protocol unix,inet,inet6,netlink
