Archive TV for Linux (64-bit, x86_64)
=====================================

Run:   ./archive-tv        (from this folder; no install needed)

You need these system libraries (most desktops already have them):
  Debian/Ubuntu:  sudo apt install libgtk-3-0 libmpv2 libegl1 libgl1
  Fedora:         sudo dnf install gtk3 mpv-libs mesa-libEGL mesa-libGL
  Arch:           sudo pacman -S gtk3 mpv

Notes
  * Settings and channel data live in ~/.local/share/com.archivetv.archive_tv_player/ArchiveTV
  * Without a GPU (a virtual machine, say) the launcher switches to software video by itself.
    Force it with:  ARCHIVETV_SOFTWARE_VIDEO=1 ./archive-tv
  * No built-in weather web page on Linux: the native weather screens are used.
  * The remote (R key, or the menu) opens in a small Chromium/Chrome/Edge/Brave window; with none of those
    installed it uses a Firefox window or your default browser. The phone remote (menu: Remote) works too.
  * Not tested on real hardware yet (only in virtual machines).

All video and audio comes from the Internet Archive (archive.org) and its uploaders. We are not
responsible for the content, and Archive TV is not affiliated with or endorsed by the Internet
Archive. Some channels (such as Headliner, Teaser and Haunt) can include mature content, including
nudity, in their late-night hours. Licence: GPL-3.0 (see LICENSE).
