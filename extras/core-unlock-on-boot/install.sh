#!/bin/bash
# Unlocks the BC-250's two disabled CPU cores automatically after every cold boot (one extra restart).
# Uses rw-r-r-0644/bc250-core-unlock (MIT) at the revision bc250-control-center reviewed, checked by hash.
# Undo: sudo systemctl disable bc250-boot-core-unlock; sudo rm -r /etc/bc250-core-unlock /etc/systemd/system/bc250-boot-core-unlock.service
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
REV=fb7e5bceab0e38369006cd1a0e53b768517f6030
SHA256=b52bdcc14012c9dd222ebc71b4df11c3e976824a129f01f026bcc38c5482ccc5
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
curl -fsSL "https://raw.githubusercontent.com/rw-r-r-0644/bc250-core-unlock/$REV/bc250-unlock-cores.py" -o "$TMP"
echo "$SHA256  $TMP" | sha256sum -c -
install -d -m 0755 /etc/bc250-core-unlock
install -m 0755 -o root -g root "$TMP" /etc/bc250-core-unlock/bc250-unlock-cores.py
install -m 0755 -o root -g root "$HERE/bc250-boot-core-unlock.sh" /etc/bc250-core-unlock/
install -m 0644 -o root -g root "$HERE/bc250-boot-core-unlock.service" /etc/systemd/system/
restorecon -R /etc/bc250-core-unlock /etc/systemd/system/bc250-boot-core-unlock.service 2>/dev/null || :
systemctl daemon-reload
systemctl enable bc250-boot-core-unlock.service
# bc250-control-center's own unlock disables the GPU governor and leaves it off.
if systemctl cat cyan-skillfish-governor-smu.service >/dev/null 2>&1; then
    systemctl enable --now cyan-skillfish-governor-smu.service
fi
echo "Installed. From the next power-on the cores unlock by themselves (one automatic restart)."
