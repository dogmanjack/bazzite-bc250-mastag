# Bazzite BC-250 MastaG

Bazzite for the AMD BC-250 with the kernel and Mesa that [MastaG's linux-cachyos-bc250](https://github.com/MastaG/linux-cachyos-bc250)
ships for CachyOS, so KytyPS5-Native (and everything else tuned on that setup) runs on Bazzite on the
same kernel and driver code it was developed on.

> **Status:** built on official Bazzite (`bazzite-deck` stable-45). The kernel and Mesa were tested on
> one BC-250 (Bazzite 43 on 62fixolab's `bazzite-bc250-patched-deck-40cu` image, 40 CU unlock, 8-core
> unlock) running KytyPS5-Native; the Fedora 45 build on the official base is not yet tested on hardware.
> No prebuilt image is published yet: build it yourself (below). Use at your own risk; your current
> system stays in the boot menu as a fallback.

| Part | What | From |
| --- | --- | --- |
| `kernel/` | `kernel-bc250` 7.3.8: CachyOS `cachyos-7.3.8-1` + MastaG's 40 BC-250 patches, his 7.3.8-1.482 `.config`, clang ThinLTO, x86-64-v3, `-mtune=znver2` | [CachyOS/linux](https://github.com/CachyOS/linux), [MastaG/linux-cachyos-bc250 `patches/linux-cachyos`](https://github.com/MastaG/linux-cachyos-bc250/tree/main/patches/linux-cachyos) |
| `mesa/` | Mesa 26.3.1 (Fedora's package) + MastaG's 7 BC-250 patches, 64- and 32-bit, x86-64-v3 / znver2 on 64-bit | [Fedora rpms/mesa](https://src.fedoraproject.org/rpms/mesa), [MastaG `patches/mesa`](https://github.com/MastaG/linux-cachyos-bc250/tree/main/patches/mesa) |
| `deps/` | Rawhide's `venus-protocol` and `DirectX-Headers`, rebuilt for the base image's Fedora: build-only dependencies of Mesa 26.3 | Fedora rawhide |
| `image/` | The image: official Bazzite (`bazzite-deck` stable-45, pinned by digest) with the BC-250 GPU clock governor added, the kernel and Mesa swapped, a fresh initramfs, Kyty's kernel arguments | [Bazzite](https://github.com/ublue-os/bazzite), [filippor's cyan-skillfish-governor](https://github.com/filippor/cyan-skillfish-governor) |

## The kernel

The BC-250 patch set, applied in order to the CachyOS tag (all apply without fuzz):

- **GPU memory and queues (KytyPS5):** KFD end-of-pipe events (0024), NO_HWS static-VMID and
  runlist TLB flushes (0008, 0025, 0028), flush-type knob (0026), MTYPE C_RW_S (0027), second gfx ring
  (0023), Valve's `AMDGPU_VM_EXPLICIT_SYNC` for GEM_VA (0030/0031), deferred TLB flushes (0032),
  partial-unmap remainders kept mapped (0033), 2 MiB GEM CPU faults (0034), freed-run clears (0035), huge-PDE remainders kept mapped (0040),
  live VM flush for running GPU work (0036, 0038), opt-in 2 MiB CPU mappings (0037: `amdgpu.bc250_huge_fault=1`).
- **Display (upstream backport):** RGBA8888 scanout (0039).
- **Hardware:** 40 CU unlock (0011, 0029: `amdgpu.bc250_cc_write_mode`, `bc250_cc_wgp_mask`), GFX1013
  PASID TLB invalidation and compute GFXOFF guard (0006, 0007), SCLK range (0010), PSP/CCP (0020).
- **Display:** DCN201 HDMI 2.1 PCON, DSC, CH7218 adapter quirks and VRR (0012-0019, 0022), relink
  after long blanks (0014).
- **Sensors:** 8-core metrics and telemetry (0001-0004), `nct6687` fans/temperatures, `bc250_vrm`
  (loads by itself), `bc250_memory` GDDR6 temperatures (opt-in: `modules-load.d`).

Differences from MastaG's Arch package, none in the GPU driver: SELinux is in `CONFIG_LSM` (Bazzite
runs SELinux), `CONFIG_AMD_PRIVATE_COLOR=y` (as Bazzite's kernel, for gamescope HDR), Fedora's clang
instead of CachyOS's clang 23.

Not included: the out-of-tree modules Bazzite builds for its own kernel (`kernel-modules-akmods`:
xone, v4l2loopback, zenergy, evdi, vhba, gcadapter_oc, wheel and Razer drivers, ZFS, handheld
drivers). The modules are unsigned (key generated per build): Secure Boot must be off, as for
KytyPS5's GPU helper anyway.

## Kernel arguments

`image/system_files/usr/lib/bootc/kargs.d/10-bc250-kyty.toml` asks for
`ttm.pages_limit=3670016 amdgpu.sched_policy=2 amdgpu.vm_update_mode=0 amdgpu.cwsr_enable=0`.
Without bootc, set them once: `rpm-ostree kargs --append-if-missing=<arg>` for each.
For the 40 CU unlock, add `amdgpu.bc250_cc_write_mode=3` (the kernel unlocks at load); it is not on by
default. Official Bazzite has no runtime CU unlock tools; if you come from 62fixolab's 40 CU image, its
runtime unlock goes away with the switch, so add this argument to keep 40 CUs.

## Building

Everything builds in a container of the base image's Fedora (distrobox/toolbox, Fedora 45 for the
default base) with `rpm-build` and `mock`. For another Fedora, set `FEDORA=<version>` for the build
scripts and pass a base image of that version to `build-image.sh`.

```sh
scripts/build-kernel.sh     # rpmbuild of kernel/kernel-bc250.spec       (~2-3 h on a BC-250)
scripts/build-mesa.sh       # mock chain: deps + Mesa, x86_64 and i386    (~1-2 h)
scripts/build-image.sh      # podman build of image/ with the RPMs
```

## Installing on Bazzite

```sh
scripts/build-kernel.sh && scripts/build-mesa.sh      # RPMs land in out/rpms
scripts/build-image.sh                                # or: build-image.sh <tag> <base image>
podman save --format oci-archive -o bazzite-bc250-mastag.oci.tar localhost/bazzite-bc250-mastag:latest
sudo scripts/switch-to-image.sh bazzite-bc250-mastag.oci.tar
```

If you build on an older base than Mesa 26.3 needs (Bazzite 43 from early 2026 is), also put that
Fedora's current `libdrm` and `expat` (x86_64 and i686) in `out/rpms`, e.g. in the build container:
`dnf download --arch x86_64 --arch i686 --destdir out/rpms libdrm expat`.

The default base is official `bazzite-deck`; for a desktop install pass `ghcr.io/ublue-os/bazzite` or
`bazzite-gnome` (same Fedora) as the base. The switch keeps your layered packages, drops the
`amdgpu-bc250-kmod` add-on if you had it (this kernel has its own amdgpu) and adds a new boot entry.
To take a newer Bazzite, update the digest in `image/Containerfile` and `scripts/build-image.sh`.
To go back, pick the previous entry in the boot menu, or `rpm-ostree rollback`.

Check after the first boot: `uname -r` shows `...bc250...`, and
`cat /sys/module/amdgpu/parameters/bc250_vm_flush` prints a value.

The image also carries MastaG's `bc250-fixes`: `vm.compact_unevictable_allowed=0`,
`lru_gen/min_ttl_ms=0` (CachyOS's 100 can OOM-kill games with memory free) and
`bc250-ksoftirqd-rt.service`.

## Extra: 8-core unlock at every cold boot

The [bc250-core-unlock](https://github.com/rw-r-r-0644/bc250-core-unlock) write survives warm reboots
only. `extras/core-unlock-on-boot/` runs it (at the revision bc250-control-center reviewed, checked by
hash) whenever the system starts with 6 cores, then restarts once. It gives up after a failed
attempt instead of looping, and re-enables `cyan-skillfish-governor-smu`, which the control center's
unlock button disables and leaves off (GPU stuck at 1500 MHz). Stress-test the extra cores first.

```sh
sudo extras/core-unlock-on-boot/install.sh
```

## License

The kernel patches and sources are GPL-2.0 (some GPL-2.0-or-later OR MIT, see each file), the Mesa
patches MIT, as their upstreams. This repository's own scripts and packaging: MIT (`LICENSE`).

## Credits

MastaG and the linux-cachyos-bc250 contributors (Kim Hagen, erewego, onlinermm and others) for the
patches; CachyOS for the kernel and its Fedora packaging; Fedora for Mesa's packaging; 62fixolab for
the BC-250 Bazzite images this project started from; filippor for cyan-skillfish-governor; rw-r-r-0644
for bc250-core-unlock; the Bazzite and Universal Blue projects.
