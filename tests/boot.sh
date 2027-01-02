#!/usr/bin/env bash
set -euo pipefail

image=$1/bzImage
build=$2/lib/modules/$4/build
modules=$3/lib/modules/$4
release=$4
initrd=$5
report=$6
config=$build/.config

# Inspect the actual compiled configuration and ELF, not just our requests.
for setting in X86_32=y M586MMX=y X86_MINIMUM_CPU_FAMILY=5 PHYSICAL_START=0x200000 \
    MODULES=y DUMMY=m PATA_LEGACY=y FILE_LOCKING=y INOTIFY_USER=y \
    DRM=y DRM_VESADRM=y DRM_FBDEV_EMULATION=y FRAMEBUFFER_CONSOLE=y \
    ATA_PIIX=y EXT4_FS=y FB_NEOMAGIC=m YENTA=m YENTA_TOSHIBA=y PCMCIA_PCNET=m; do
    grep -Fx "CONFIG_$setting" "$config"
done
if grep -E '^CONFIG_(64BIT|X86_PAE|X86_CMOV|SMP|FB_VESA|SYSFB_SIMPLEFB)=[ym]$' "$config"; then
    echo 'Unexpected feature enabled for the Pentium MMX' >&2
    exit 1
fi
readelf -h "$build/vmlinux" > elf-header
grep -E 'Class: +ELF32$' elf-header
grep -E 'Machine: +Intel 80386$' elf-header
test -s "$modules/modules.order"
test -s "$image"

{
    echo "## Linux $release on Pentium MMX"
    printf 'Kernel size in bytes: %s\n\n' "$(stat -c %s "$image")"
    printf 'Modules built: %s\n\n' "$(wc -l < "$modules/modules.order")"
    printf 'Kernel SHA-256: %s\n\n' "$(sha256sum "$image" | cut -d' ' -f1)"
} > "$report"

for ram in 64 32; do
    echo "Testing with $ram MiB"
    log="serial-$ram.log"
    timeout 90s qemu-system-i386 -machine pc,accel=tcg -cpu pentium,mmx=on \
        -m "$ram" -smp 1 -nic none -vga std -display none -monitor none -serial stdio \
        -no-reboot -kernel "$image" -initrd "$initrd" \
        -append 'console=ttyS0,115200 panic=1 quiet vga=0x311' > "$log.raw" 2>&1 || {
            cat "$log.raw" >&2
            exit 1
        }
    tr -d '\r' < "$log.raw" | tee "$log"
    if grep -Eq 'Kernel panic|Oops:|BUG:' "$log"; then
        exit 1
    fi
    grep -Fxq "Running kernel $release" "$log"
    grep -Eq '^cpu family[[:space:]]*:[[:space:]]*5$' "$log"
    grep -Eq '^flags[[:space:]]*:.*[[:space:]]mmx([[:space:]]|$)' "$log"
    grep -Fxq 'Guest file locking and notifications ready' "$log"
    grep -Fxq 'Guest DRM card ready' "$log"
    grep -Eq '^0 .*drmfb' "$log"
    grep -Fxq 'Libretto module loaded' "$log"
    grep -Eq '^MemTotal: +[1-9][0-9]* kB$' "$log"
    grep -Eq '^MemAvailable: +[1-9][0-9]* kB$' "$log"
    {
        echo "### $ram MiB"
        echo 'The guest found a DRM framebuffer, tested file locking and notifications, and loaded dummy.ko.'
        grep -E '^Mem(Total|Available):' "$log" | sed 's/^/- /'
        echo
    } >> "$report"
done
