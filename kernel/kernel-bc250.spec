# MastaG's linux-cachyos-bc250 kernel (CachyOS stable + the BC-250 patch set, including Valve's
# AMDGPU_VM_EXPLICIT_SYNC series), packaged the Fedora way so it can replace the kernel of a
# Bazzite / Fedora Atomic image. The packaging follows CachyOS's own Fedora spec
# (github.com/CachyOS/copr-linux-cachyos, sources/kernel-cachyos); the kernel source, the patches,
# the configuration and the compiler flags follow MastaG's PKGBUILD preparation
# (github.com/MastaG/linux-cachyos-bc250, scripts/prepare-pkgbuild.sh and build-package.sh).
#
# Differences from MastaG's Arch package, all outside the GPU driver:
#   - CONFIG_LSM lists selinux: Bazzite and Fedora run SELinux, the CachyOS list leaves it out.
#   - CONFIG_AMD_PRIVATE_COLOR=y: the AMD color properties Bazzite's kernel has and its gamescope
#     uses for HDR.
#   - Fedora's clang instead of CachyOS's, and no AutoFDO/Propeller profile (CachyOS's CI kernels
#     are not profiled either).

%define __spec_install_post %{__os_install_post}
%define _build_id_links none
%define _default_patch_fuzz 0
# rpm generates the kmod(name.ko) provides only for /lib/modules; the modules live in /usr/lib/modules.
# Packages such as usbip require modules by those names.
%global __kmod_path ^(/usr)?/lib/modules/.*/(modules.builtin|.*\.ko|.*\.ko\.gz|.*\.ko\.bz2|.*\.ko\.xz|.*\.ko\.zst)$
%define debug_package %{nil}
%undefine __brp_mangle_shebangs
%undefine _auto_set_build_flags
%undefine _include_frame_pointers

# CachyOS release tag cachyos-%%{version}-%%{_cachyos_release}, as MastaG's 7.3.8-1.482 build.
%define _cachyos_release 1
%define _tag cachyos-%{version}-%{_cachyos_release}
# Our own revision of the packaging and patch set on that tag.
%define _bc250_rev 1

%define _kver %{version}-%{release}.%{_arch}
%define _kernel_dir %{_prefix}/lib/modules/%{_kver}
%define _devel_dir %{_usrsrc}/kernels/%{_kver}

# MastaG builds with clang ThinLTO (the CachyOS default) and -mtune=znver2 on an x86-64-v3 baseline.
%define _llvm CC=clang CXX=clang++ LD=ld.lld LLVM=1 LLVM_IAS=1
%define _make make %{?_smp_mflags} %{_llvm} KCFLAGS=-mtune=znver2 EXTRAVERSION=-%{release}.%{_arch}

Name:           kernel-bc250
Summary:        CachyOS kernel with MastaG's AMD BC-250 patches, for Bazzite
Version:        7.3.8
Release:        %{_cachyos_release}.bc250.%{_bc250_rev}%{?dist}
License:        GPL-2.0-only
URL:            https://github.com/MastaG/linux-cachyos-bc250
ExclusiveArch:  x86_64

Requires:       %{name}-core = %{version}-%{release}
Requires:       %{name}-modules = %{version}-%{release}
Provides:       kernel = %{version}-%{release}
Provides:       installonlypkg(kernel)

BuildRequires:  bc bison dwarves elfutils-devel flex gcc gettext-devel kmod make openssl openssl-devel
BuildRequires:  perl-Carp perl-devel perl-generators perl-interpreter python3-devel python3-pyyaml
BuildRequires:  python-srpm-macros rust rust-src bindgen rustfmt clang lld llvm zstd rsync hostname

Source0:        https://github.com/CachyOS/linux/releases/download/%{_tag}/%{_tag}.tar.gz
# MastaG's linux-cachyos-bc250 7.3.8-1.482 configuration (its -headers package's .config).
Source1:        config-mastag-7.3.8-1.482
# Out-of-tree hwmon drivers MastaG's build puts in drivers/hwmon (pinned as his CI pins them).
Source10:       nct6687.c
Source11:       bc250_vrm_core.c
Source12:       nct6687_smbus.c
Source13:       nct6687_smbus.h
Source14:       bc250_memory.c
Source15:       bc250_smu.c
Source16:       bc250_smu.h
Source17:       bc250_smu_patch.c

# CachyOS's PKGBUILD applies this to every LTO kernel.
Patch0:         dkms-clang.patch
# MastaG's BC-250 patch set, patches/linux-cachyos, in order.
Patch1:         0001-bc250-8core-metrics.patch
Patch2:         0002-bc250-telemetry-gpu-load.patch
Patch3:         0003-bc250-full-telemetry.patch
Patch4:         0004-bc250-telemetry-cache.patch
Patch5:         0005-nct6687d-hwmon.patch
Patch6:         0006-gfx1013-pasid-tlb-invalidation.patch
Patch7:         0007-gfx1013-compute-gfxoff-guard.patch
Patch8:         0008-bc250-kfd-flush-tlb-by-runlist.patch
Patch9:         0009-amdgpu-ttm-null-page-guard.patch
Patch10:        0010-cyan-skillfish-sclk-range.patch
Patch11:        0011-bc250-40cu-unlock.patch
Patch12:        0012-dcn201-hdmi21-pcon.patch
Patch13:        0013-dcn201-enable-dsc.patch
Patch14:        0014-cs-relink-after-long-blank.patch
Patch15:        0015-ch7218-pcon-quirk.patch
Patch16:        0016-ch7218-dsc-restore.patch
Patch17:        0017-ch7218-vrr-allowlist.patch
Patch18:        0018-pcon-force-dsc.patch
Patch19:        0019-pcon-vrr-hf-vsdb.patch
Patch20:        0020-bc250-psp-ccp.patch
Patch21:        0021-bc250-vrm-memory-hwmon.patch
Patch22:        0022-ch7218-vrr-assert.patch
Patch23:        0023-bc250-gfx10-second-gfx-ring.patch
Patch24:        0024-bc250-kfd-eop-events.patch
Patch25:        0025-bc250-kfd-nohws-vmid-flush.patch
Patch26:        0026-bc250-gmc-flush-type-knob.patch
Patch27:        0027-bc250-mtype-rw-c-rw-s.patch
Patch28:        0028-bc250-gmc-kfd-vmid-mmio-flush.patch
Patch29:        0029-bc250-cc-wgp-mask.patch
Patch30:        0030-amdgpu-vm-update-ctx.patch
Patch31:        0031-amdgpu-vm-explicit-sync-prt-unmaps.patch
Patch32:        0032-bc250-gem-va-defer-tlb-flush.patch
Patch33:        0033-amdgpu-vm-keep-partial-unmap-remainders.patch
Patch34:        0034-bc250-gem-fault-prefault.patch
Patch35:        0035-amdgpu-vm-clear-freed-runs.patch
Patch36:        0036-bc250-vm-live-flush.patch
Patch37:        0037-bc250-gem-huge-fault.patch
Patch38:        0038-bc250-vm-live-flush-ack.patch
Patch39:        0039-amdgpu-dm-rgba8888.patch
Patch40:        0040-amdgpu-vm-keep-huge-remainder.patch

%description
The meta package for %{name}: the CachyOS stable kernel with MastaG's AMD BC-250 patch set
(40 CU unlock, KFD end-of-pipe events and TLB flushes, second gfx ring, AMDGPU_VM_EXPLICIT_SYNC,
deferred TLB flushes, partial-unmap remainders, DCN201 HDMI 2.1 PCON and DSC, BC-250 telemetry,
nct6687, VRM and GDDR6 sensors).

%prep
%setup -q -n %{_tag}
%autopatch -p1 -v

    # As MastaG's PKGBUILD: the pinned hwmon sources go next to the patch that adds their Kconfig.
    install -m644 %{SOURCE10} %{SOURCE11} %{SOURCE12} %{SOURCE13} %{SOURCE14} %{SOURCE15} \
        %{SOURCE16} %{SOURCE17} drivers/hwmon/
    # bc250_memory is opt-in (it patches the SMU when it loads): without its DMI alias udev never
    # loads it, while modules-load.d and modprobe still can.
    grep -qx 'MODULE_DEVICE_TABLE(dmi, bc250_dmi_table);' drivers/hwmon/bc250_memory.c
    sed -i '/^MODULE_DEVICE_TABLE(dmi, bc250_dmi_table);$/d' drivers/hwmon/bc250_memory.c

    cp %{SOURCE1} .config
    scripts/config --set-str LSM lockdown,yama,integrity,selinux,bpf,landlock,ipe
    scripts/config -e AMD_PRIVATE_COLOR
    # Fedora's kernel-install and dracut find the kernel by its own name; leave the hostname alone.
    scripts/config -u DEFAULT_HOSTNAME
    %{_make} olddefconfig
    echo "Configuration changes from MastaG's .config:"
    diff -u %{SOURCE1} .config | grep -E '^[-+][^-+]' | grep -vE 'CONFIG_(CC_VERSION_TEXT|CLANG_VERSION|LLD_VERSION|RUSTC_VERSION|RUSTC_LLVM_VERSION|BINDGEN_VERSION_TEXT|RUSTC_VERSION_TEXT|PAHOLE_VERSION|GCC_ASM_GOTO_OUTPUT_BROKEN|AS_VERSION|LD_VERSION|CC_HAS_|AS_HAS_|LD_CAN_|TOOLS_SUPPORT_|RUSTC_HAS_|ARCH_SUPPORTS_|CC_IS_|AS_IS_|LD_IS_)' || :
    # The settings the BC-250 depends on must have survived olddefconfig.
    for o in DRM_AMDGPU=m HSA_AMD=y HSA_AMD_SVM=y SENSORS_NCT6687=m SENSORS_BC250_VRM=m \
             SENSORS_BC250_MEMORY=m SECURITY_SELINUX=y AMD_PRIVATE_COLOR=y LTO_CLANG_THIN=y \
             X86_64_VERSION=3 EROFS_FS=m OVERLAY_FS=m; do
        grep -qx "CONFIG_$o" .config || { echo "ERROR: CONFIG_$o is not set"; exit 1; }
    done

%build
    %{_make} all
    %{_make} -C tools/bpf/bpftool vmlinux.h feature-clang-bpf-co-re=1

%install
    test "$(%{_make} -s kernelrelease)" = "%{_kver}"
    install -Dm644 "$(%{_make} -s image_name)" %{buildroot}%{_kernel_dir}/vmlinuz
    zstd -T0 -19 -q < Module.symvers > %{buildroot}%{_kernel_dir}/symvers.zst
    %{_make} INSTALL_MOD_PATH=%{buildroot}%{_prefix} INSTALL_MOD_STRIP=1 DEPMOD=/doesnt/exist modules_install
    install -m644 .config %{buildroot}%{_kernel_dir}/config
    install -m644 System.map %{buildroot}%{_kernel_dir}/System.map

    # Development files, for akmods and other out-of-tree modules (as CachyOS's Fedora spec).
    install -Dt %{buildroot}%{_devel_dir} -m644 .config Makefile Module.symvers System.map tools/bpf/bpftool/vmlinux.h
    cp --parents $(find -type f -name "Makefile*" -o -name "Kconfig*") %{buildroot}%{_devel_dir}
    rm -rf %{buildroot}%{_devel_dir}/scripts %{buildroot}%{_devel_dir}/include
    cp -a scripts %{buildroot}%{_devel_dir}
    rm -rf %{buildroot}%{_devel_dir}/scripts/tracing
    rm -f %{buildroot}%{_devel_dir}/scripts/spdxcheck.py
    for f in security/selinux/include/classmap.h security/selinux/include/initial_sid_to_string.h \
             security/selinux/include/policycap_names.h security/selinux/include/policycap.h \
             tools/include/tools/be_byteshift.h tools/include/tools/le_byteshift.h \
             tools/build/Build.include tools/build/fixdep.c tools/objtool/sync-check.sh \
             tools/scripts/utilities.mak tools/objtool/Build tools/lib/bpf/Build \
             arch/x86/entry/syscalls/syscall_32.tbl arch/x86/entry/syscalls/syscall_64.tbl \
             arch/x86/tools/relocs_32.c arch/x86/tools/relocs_64.c arch/x86/tools/relocs.c \
             arch/x86/tools/relocs_common.c arch/x86/tools/relocs.h arch/x86/purgatory/purgatory.c \
             arch/x86/purgatory/stack.S arch/x86/purgatory/setup-x86_64.S arch/x86/purgatory/entry64.S \
             arch/x86/boot/string.h arch/x86/boot/string.c arch/x86/boot/ctype.h \
             scripts/syscalltbl.sh scripts/syscallhdr.sh tools/arch/x86/tools/gen-insn-attr-x86.awk; do
        cp -a --parents "$f" %{buildroot}%{_devel_dir}
    done
    cp -a --parents tools/include/linux/compiler* tools/include/linux/types.h tools/bpf/resolve_btfids \
        tools/include/asm tools/include/asm-generic tools/include/linux tools/include/uapi/asm \
        tools/include/uapi/asm-generic tools/include/uapi/linux tools/include/vdso tools/lib/subcmd \
        tools/lib/*.c tools/objtool/*.[ch] tools/objtool/include/objtool/*.h tools/lib/bpf \
        arch/x86/include tools/arch/x86/include tools/objtool/arch/x86 tools/arch/x86/lib \
        %{buildroot}%{_devel_dir}
    cp -a include %{buildroot}%{_devel_dir}/include
    install -Dm644 sound/soc/sof/sof-audio.h %{buildroot}%{_devel_dir}/sound/soc/sof/sof-audio.h
    install -Dm755 tools/objtool/objtool %{buildroot}%{_devel_dir}/tools/objtool/objtool
    install -Dm755 tools/objtool/fixdep %{buildroot}%{_devel_dir}/tools/objtool/fixdep
    find %{buildroot}%{_devel_dir}/scripts %{buildroot}%{_devel_dir}/tools \( -iname "*.o" -o -iname "*.cmd" \) -delete
    touch -r %{buildroot}%{_devel_dir}/Makefile \
        %{buildroot}%{_devel_dir}/include/generated/uapi/linux/version.h \
        %{buildroot}%{_devel_dir}/include/config/auto.conf

    rm -rf %{buildroot}%{_kernel_dir}/build %{buildroot}%{_kernel_dir}/source
    ln -s %{_devel_dir} %{buildroot}%{_kernel_dir}/build
    ln -s build %{buildroot}%{_kernel_dir}/source

    # The module signing key is generated per build and must not be shipped.
    test ! -e %{buildroot}%{_devel_dir}/certs/signing_key.pem

%package core
Summary:        The kernel image of %{name}
AutoReq:        no
Provides:       kernel = %{version}-%{release}
Provides:       kernel-core = %{version}-%{release}
Provides:       kernel-core-uname-r = %{_kver}
Provides:       kernel-uname-r = %{_kver}
Provides:       installonlypkg(kernel)
Requires:       %{name}-modules = %{version}-%{release}
Requires(pre):  coreutils
Requires(pre):  dracut >= 027
Requires(pre):  systemd >= 203-2
Recommends:     linux-firmware

%description core
The kernel image (vmlinuz) of %{name}.

%posttrans core
    if [ ! -e /run/ostree-booted ]; then
        depmod -a %{_kver}
        /bin/kernel-install add %{_kver} %{_kernel_dir}/vmlinuz || exit $?
    fi

%preun core
    if [ ! -e /run/ostree-booted ]; then
        /bin/kernel-install remove %{_kver} || exit $?
    fi

%files core
%license COPYING
%{_kernel_dir}/vmlinuz
%{_kernel_dir}/modules.builtin*
%{_kernel_dir}/symvers.zst
%{_kernel_dir}/config
%{_kernel_dir}/System.map

%package modules
Summary:        Kernel modules of %{name}
AutoReq:        no
Provides:       kernel-modules = %{version}-%{release}
Provides:       kernel-modules-core = %{version}-%{release}
Provides:       kernel-modules-extra = %{version}-%{release}
Provides:       kernel-modules-uname-r = %{_kver}
Provides:       kernel-modules-core-uname-r = %{_kver}
Provides:       kernel-modules-extra-uname-r = %{_kver}
Provides:       installonlypkg(kernel-module)
Requires:       kernel-uname-r = %{_kver}

%description modules
The kernel modules of %{name}, including nct6687, bc250_vrm and bc250_memory.

%posttrans modules
    /sbin/depmod -a %{_kver}

%files modules
%dir %{_kernel_dir}
%{_kernel_dir}/modules.order
%{_kernel_dir}/build
%{_kernel_dir}/source
%{_kernel_dir}/kernel

%package devel
Summary:        Headers and makefiles to build modules for %{name}
AutoReqProv:    no
Provides:       kernel-devel = %{version}-%{release}
Provides:       kernel-devel-uname-r = %{_kver}
Provides:       installonlypkg(kernel)
Requires:       findutils perl-interpreter openssl-devel elfutils-libelf-devel bison flex make clang lld llvm

%description devel
Headers and makefiles sufficient to build modules against %{name}. It was built with clang:
build modules with LLVM=1.

%files devel
%{_devel_dir}

%package devel-matched
Summary:        Matching core and devel packages of %{name}
Provides:       kernel-devel-matched = %{version}-%{release}
Requires:       %{name}-core = %{version}-%{release}
Requires:       %{name}-devel = %{version}-%{release}

%description devel-matched
Installs the matching core and devel packages of %{name}.

%files devel-matched

%files

%changelog
* Mon Dec 07 2026 BC-250 community build - 7.3.8-1.bc250.1
- CachyOS cachyos-7.3.8-1 (upstream's TLB invalidation fence fix) with MastaG's patch set
  0001-0040 as rebased onto 7.3.8 (0019, 0030, 0032, 0036 changed), and his 7.3.8-1.482
  configuration.
- 0036/0038: live VM flush; 0037: opt-in 2 MiB CPU mappings; 0039: RGBA8888 scanout;
  0040: the kept part of a split huge PDE stays mapped.
- kmod() provides for the modules under /usr/lib/modules (usbip and others require them).

* Thu Dec 03 2026 BC-250 community build - 7.3.7-2.bc250.1
- CachyOS cachyos-7.3.7-2 with MastaG's linux-cachyos-bc250 patch set 0001-0035 and
  his 7.3.7-2.469 configuration, packaged for Fedora 43 / Bazzite.
