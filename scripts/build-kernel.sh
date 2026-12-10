#!/bin/bash
# Builds the kernel-bc250 RPMs. Run inside a container of the base image's Fedora (FEDORA, default 45)
# with rpm-build and the spec's BuildRequires (dnf builddep kernel/kernel-bc250.spec). Output: out/rpms/.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
FEDORA=${FEDORA:-45}
W=${WORK:-$ROOT/_work/kernel}
mkdir -p "$W/SOURCES" "$ROOT/out/rpms"
spec=$ROOT/kernel/kernel-bc250.spec
tag=$(sed -n 's/^%define _cachyos_release \([0-9]*\)$/\1/p' "$spec")
ver=$(sed -n 's/^Version: *//p' "$spec")
src=cachyos-$ver-$tag.tar.gz
if [ ! -f "$W/SOURCES/$src" ]; then
    curl -fL --retry 5 -o "$W/SOURCES/$src" "https://github.com/CachyOS/linux/releases/download/cachyos-$ver-$tag/$src"
    curl -fL --retry 5 -o "$W/SOURCES/$src.asc" "https://github.com/CachyOS/linux/releases/download/cachyos-$ver-$tag/$src.asc"
fi
if command -v gpg >/dev/null; then
    export GNUPGHOME=$(mktemp -d)
    gpg -q --keyserver hkps://keyserver.ubuntu.com --recv-keys \
        E18447AC260021D31F3FF6C4C8A2A4774B8B63C4 E8B9AA39F054E30E8290D492C3C4820857F654FE
    gpg --verify "$W/SOURCES/$src.asc" "$W/SOURCES/$src"
fi
ln -sf "$ROOT"/kernel/config-* "$ROOT"/kernel/patches/* "$ROOT"/kernel/sources/* "$W/SOURCES/"
rpmbuild -bb --define "_topdir $W" --define "dist .fc$FEDORA" --define "_smp_mflags -j$(nproc)" "$spec"
cp -v "$W"/RPMS/x86_64/kernel-bc250-*.rpm "$ROOT/out/rpms/"
