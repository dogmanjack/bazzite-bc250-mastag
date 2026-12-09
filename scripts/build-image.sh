#!/bin/bash
# Builds the image from image/ with the RPMs in out/rpms. Usage: build-image.sh [tag] [base image]
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
tag=${1:-localhost/bazzite-bc250-mastag:latest}
base=${2:-ghcr.io/62fixolab/bazzite-bc250-patched-deck-40cu:latest}
rm -rf "$ROOT/image/rpms"; mkdir -p "$ROOT/image/rpms"
cp "$ROOT"/out/rpms/kernel-bc250-{core,modules,devel,devel-matched}-[0-9]*.x86_64.rpm "$ROOT"/out/rpms/kernel-bc250-[0-9]*.x86_64.rpm "$ROOT/image/rpms/"
cp "$ROOT"/out/rpms/mesa-*.rpm "$ROOT/image/rpms/"
# Newer libdrm and expat from Fedora updates, when the base image is older than this Mesa needs.
cp "$ROOT"/out/rpms/libdrm-*.rpm "$ROOT"/out/rpms/expat-*.rpm "$ROOT/image/rpms/" 2>/dev/null || :
podman build --pull=missing --build-arg BASE_IMAGE="$base" -t "$tag" "$ROOT/image"
