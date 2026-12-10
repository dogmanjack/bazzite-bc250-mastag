#!/bin/bash
# Switches an rpm-ostree system (Bazzite) to a locally built image as a NEW boot entry; the current
# system stays in the boot menu (pick the older entry to go back).
# Usage: sudo scripts/switch-to-image.sh <image.oci.tar> [tag]
#   build the tar with: podman save --format oci-archive -o image.oci.tar localhost/bazzite-bc250-mastag:latest
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
IMG=${1:?usage: switch-to-image.sh <image.oci.tar> [tag]}
TAG=${2:-localhost/bazzite-bc250-mastag:latest}
[ -f "$IMG" ] || { echo "Image file missing: $IMG"; exit 1; }

echo "== 1/2  Clear any update queued earlier"
rpm-ostree cleanup -p

echo "== 2/2  Switch to the image (layered packages are kept)"
# rpm-ostree may not read an archive in a home folder (mode 700), so load it into root's image store.
podman load -i "$IMG"
podman image exists "$TAG" || { echo "The archive does not contain $TAG"; exit 1; }
# Coming from a 62fixolab BC-250 image: its amdgpu-bc250 add-on driver is replaced by this kernel's own amdgpu.
if rpm -q amdgpu-bc250-kmod >/dev/null 2>&1; then
    rpm-ostree rebase "ostree-unverified-image:containers-storage:$TAG" --uninstall amdgpu-bc250-kmod
else
    rpm-ostree rebase "ostree-unverified-image:containers-storage:$TAG"
fi
# Older amdgpu-bc250 setups set these; MastaG's kernel has tested defaults.
for k in amdgpu.bc250_tlb_flush_type=0 amdgpu.bc250_gfx_queues=2 amdgpu.bc250_flush_pasid_kiq=0 amdgpu.bc250_flush_by_runlist=3; do
    if grep -qw -- "$k" /proc/cmdline; then rpm-ostree kargs --delete="$k"; fi
done
echo; rpm-ostree status | sed -n 1,12p
echo; echo "Done. Power off and on to start the new system. The old one is the second boot menu entry."
