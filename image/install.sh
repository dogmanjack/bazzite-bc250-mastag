#!/bin/bash
# Runs inside the image build (Containerfile): replaces the base image's kernel and Mesa with the
# BC-250 builds in /ctx/rpms and rebuilds the initramfs for the new kernel.
set -euxo pipefail
R=/ctx/rpms

# --- GPU clock governor ---------------------------------------------------------------------------
# Official Bazzite does not ship the BC-250 governor (without it the GPU stays at a fixed clock).
# Installed from filippor's COPR (the governor's author), before the kernel swap below so dnf still
# sees a consistent system; the repo file is removed again so the image carries no extra repo.
if ! rpm -q cyan-skillfish-governor-smu >/dev/null 2>&1; then
    fedora=$(rpm -E %fedora)
    curl -fsSL --retry 5 -o /etc/yum.repos.d/_copr-filippor-bazzite.repo         "https://copr.fedorainfracloud.org/coprs/filippor/bazzite/repo/fedora-$fedora/filippor-bazzite-fedora-$fedora.repo"
    dnf5 -y install --setopt=install_weak_deps=False cyan-skillfish-governor-smu
    rm -f /etc/yum.repos.d/_copr-filippor-bazzite.repo
fi
systemctl enable cyan-skillfish-governor-smu.service

# --- Kernel ---------------------------------------------------------------------------------------
# Bazzite's kernel packages, including kernel-modules-akmods (its out-of-tree modules, built for its
# own kernel only). They are removed without their dependents: kernel-bc250 provides kernel,
# kernel-core, kernel-modules(-core/-extra) and kernel-devel(-matched) in their place.
old_kernel_pkgs=$(rpm -qa --qf '%{NAME}\n' | grep -xE 'kernel(-core|-modules|-modules-core|-modules-extra|-modules-akmods|-devel|-devel-matched|-uki-virt)?' || :)
old_kvers=$(ls /usr/lib/modules)
# Other packages built for one exact kernel (kmods, the BC-250 amdgpu module) go too.
# (kmod-libs and kmod-devel are the module-loading library itself, not kmods: they stay.)
old_kmods=$(rpm -qa --qf '%{NAME}\n' | grep -E '^(kmod-|amdgpu-bc250-kmod)' | grep -vxE 'kmod-(libs|devel)' || :)
# usbip asks for its modules as kmod(usbip-core.ko) etc. Kernel builds made before the spec's
# __kmod_path fix don't provide those names; dnf would then pull another distribution's kernel to get them.
kmod_provides=$(rpm -qp --provides "$R"/kernel-bc250-modules-*.x86_64.rpm | grep -c '^kmod(' || :)
old_usbip=""
[ "$kmod_provides" -gt 0 ] || old_usbip=$(rpm -q usbip >/dev/null 2>&1 && echo usbip || :)
rpm -e --nodeps $old_kernel_pkgs $old_kmods $old_usbip
for k in $old_kvers; do rm -rf "/usr/lib/modules/$k"; done

dnf5 -y install --setopt=install_weak_deps=False "$R"/kernel-bc250-*.x86_64.rpm
kver=$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-bc250-core)
test "$(ls /usr/lib/modules)" = "$kver"
test -f "/usr/lib/modules/$kver/vmlinuz"
depmod -a "$kver"
for m in amdgpu nct6687 bc250_vrm bc250_memory; do modinfo -k "$kver" "$m" >/dev/null; done
amdgpu_params=$(modinfo -k "$kver" -p amdgpu)
grep -q '^bc250_va_defer_tlb_flush:' <<<"$amdgpu_params"

# --- Mesa -----------------------------------------------------------------------------------------
# The BC-250 build of every Mesa package the base image has, both architectures.
mesa_pkgs=$(rpm -qa --qf '%{NAME}.%{ARCH}\n' 'mesa-*' | grep -v '^mesa-libGLU\.' | sort -u)
mesa_files=()
for na in $mesa_pkgs; do
    n=${na%.*} a=${na##*.}
    f=$(ls "$R"/"$n"-26.*."$a".rpm 2>/dev/null | grep -E "/$n-[0-9]" || :)
    [ -n "$f" ] || { echo "ERROR: no BC-250 build of $na"; exit 1; }
    mesa_files+=("$f")
done
# rpm, not dnf: the base's Terra Mesa has epoch 1, so to dnf this is a downgrade it may refuse, and the
# BC-250 set plus the newer libdrm and expat it needs (both architectures) is complete on its own.
extra_libs=$(ls "$R"/libdrm-*.rpm "$R"/expat-*.rpm 2>/dev/null || :)
rpm -Uvh --oldpackage "${mesa_files[@]}" $extra_libs
rpm -qa --qf '%{NAME}.%{ARCH} %{EPOCH}:%{VERSION}-%{RELEASE}\n' 'mesa-*' | sort
stock=$(rpm -qa --qf '%{NAME} %{RELEASE}\n' 'mesa-*' | grep -v '^mesa-libGLU ' | grep -v 'bc250' || :)
[ -z "$stock" ] || { echo "ERROR: stock Mesa left: $stock"; exit 1; }

# --- Initramfs ------------------------------------------------------------------------------------
# As Bazzite's own build: a generic (not host-only) initramfs with ostree, next to the kernel.
export DRACUT_NO_XATTR=1
dracut --no-hostonly --kver "$kver" --reproducible --zstd -v --add ostree \
    -f "/usr/lib/modules/$kver/initramfs.img"
chmod 0600 "/usr/lib/modules/$kver/initramfs.img"
initrd_list=$(lsinitrd "/usr/lib/modules/$kver/initramfs.img")
grep -q 'amdgpu.ko' <<<"$initrd_list"

# MastaG's bc250-fixes for KytyPS5-Native (system_files: sysctl.d, tmpfiles.d, the service): ksoftirqd at
# FIFO 99 above real-time game threads, enabled as in his package.
systemctl enable bc250-ksoftirqd-rt.service

# Report what still asks for something nothing provides now (informational).
rpm -Va --nofiles --nodigest --nosignature 2>&1 | grep -E 'Unsatisfied|is needed' || echo "rpm: all dependencies satisfied"

dnf5 clean all
rm -rf /var/cache/* /var/lib/dnf /tmp/* || :
