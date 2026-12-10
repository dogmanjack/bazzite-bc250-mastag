#!/bin/bash
# Builds Mesa (and its two rawhide build dependencies) for x86_64 and i386 with mock, as root inside
# a Fedora container (FEDORA, default 45: the Fedora of the base image) (sudo mock ...; --isolation=simple works in rootless podman).
# Output: out/rpms/.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
FEDORA=${FEDORA:-45}
W=${WORK:-$ROOT/_work/mesa}
mkdir -p "$W/srpms" "$ROOT/out/rpms"
fetch_sources() {  # Fedora lookaside sources listed in <dir>/sources, checked by SHA512
    local dir=$1 pkg=$2 line f h
    while read -r line; do
        set -- $line; f=${2#(}; f=${f%)}; h=$4
        [ -f "$dir/$f" ] || curl -fL --retry 5 -o "$dir/$f" "https://src.fedoraproject.org/repo/pkgs/rpms/$pkg/$f/sha512/$h/$f"
        echo "$h  $dir/$f" | sha512sum -c --quiet
    done < "$dir/sources"
}
srpms=()
for p in deps/venus-protocol:venus-protocol deps/DirectX-Headers:DirectX-Headers mesa:mesa; do
    d=$ROOT/${p%%:*} n=${p##*:}
    fetch_sources "$d" "$n"
    spec=$(ls "$d"/*.spec)
    rpmbuild -bs --define "_sourcedir $d" --define "_srcrpmdir $W/srpms" --define "dist .fc$FEDORA" "$spec"
    srpms+=("$(ls -t "$W"/srpms/"$(rpmspec -q --srpm --qf '%{name}' --define "_sourcedir $d" "$spec")"-[0-9]*.src.rpm | head -1)")
done
for arch in x86_64 i386; do
    sudo mock -r "fedora-$FEDORA-$arch" --isolation=simple --config-opts=use_bootstrap_image=False \
        --chain --localrepo="$W/repo-$arch" "${srpms[@]}"
done
find "$W"/repo-x86_64 "$W"/repo-i386 -name 'mesa-*.rpm' ! -name '*.src.rpm' ! -name '*debug*' -exec cp -v {} "$ROOT/out/rpms/" \;
