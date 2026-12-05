# Undertow Guard: the Flash player (Ruffle) in a sandbox.
# A game can read .swf files and save its progress, but can't change anything
# else in your home folder or see passwords, keys and browser data.
mkdir ${HOME}/.local/share/ruffle
mkdir ${HOME}/.config/ruffle
mkdir ${HOME}/.cache/ruffle
include disable-common.inc
include disable-devel.inc
include disable-exec.inc
include disable-programs.inc
read-only ${HOME}
read-write ${HOME}/.local/share/ruffle
read-write ${HOME}/.config/ruffle
read-write ${HOME}/.cache/ruffle
caps.drop all
netfilter
nonewprivs
noroot
seccomp
protocol unix,inet,inet6,netlink
