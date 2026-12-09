#!/bin/sh
# Unlocks the BC-250's two disabled CPU cores at every cold boot (the unlock survives warm reboots only),
# using rw-r-r-0644/bc250-core-unlock at the revision bc250-control-center reviewed, then restarts once.
# Also keeps the GPU clock governor enabled: bc250-control-center's own unlock disables it and never
# turns it back on.
#
#   8 cores up  -> nothing to do (and a failed earlier attempt is forgotten)
#   6 cores up  -> unlock, warm reboot
#   6 cores up again right after an attempt -> no retry this boot (no reboot loop); after 3 such failures
#   in a row it stops trying until /var/lib/bc250-core-unlock/failures is deleted
set -u
SCRIPT=/etc/bc250-core-unlock/bc250-unlock-cores.py
SHA256=b52bdcc14012c9dd222ebc71b4df11c3e976824a129f01f026bcc38c5482ccc5
STATE=/var/lib/bc250-core-unlock
GOVERNOR=cyan-skillfish-governor-smu.service
mkdir -p "$STATE"

keep_governor() {
    if systemctl cat "$GOVERNOR" >/dev/null 2>&1 && ! systemctl is-enabled --quiet "$GOVERNOR"; then
        echo "GPU clock governor was disabled; enabling it again"
        systemctl enable "$GOVERNOR"
        systemctl start --no-block "$GOVERNOR"
    fi
}

threads=$(grep -c '^processor' /proc/cpuinfo)
if [ "$threads" -ge 16 ]; then
    echo "8 cores (16 threads) active"
    rm -f "$STATE/attempted" "$STATE/failures"
    keep_governor
    exit 0
fi

failures=$(cat "$STATE/failures" 2>/dev/null || echo 0)
if [ -e "$STATE/attempted" ]; then
    failures=$((failures + 1))
    echo "$failures" > "$STATE/failures"
    rm -f "$STATE/attempted"
    echo "the unlock before the last restart did not bring up 8 cores ($failures failed in a row); not retrying this boot"
    keep_governor
    exit 0
fi
if [ "$failures" -ge 3 ]; then
    echo "core unlock failed 3 times in a row; stopped trying (delete $STATE/failures to try again)"
    keep_governor
    exit 0
fi

if [ "$(sha256sum "$SCRIPT" | cut -d' ' -f1)" != "$SHA256" ]; then
    echo "unlock script does not match the reviewed version; not running it"
    keep_governor
    exit 1
fi
# The governor must not talk to the SMU during the write (it is ordered after this unit, so it has not started).
systemctl stop "$GOVERNOR" 2>/dev/null
touch "$STATE/attempted"
sync
if python3 -I "$SCRIPT"; then
    echo "cores unlocked; restarting to bring them up"
    sync
    systemctl reboot --no-block
else
    echo "unlock script failed (see above); continuing with 6 cores"
    rm -f "$STATE/attempted"
    echo $((failures + 1)) > "$STATE/failures"
    keep_governor
fi
