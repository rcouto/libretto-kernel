# Libretto kernel

Build one upstream Linux mainline kernel for the Toshiba Libretto 100CT
(Pentium MMX) with Nix. The build host is x86_64 Linux. The kernel and
its matching modules target 32-bit x86. The Linux configuration starts
from `tinyconfig` with Pentium MMX, IDE, ext4, PS/2, NeoMagic and Toshiba
ToPIC PC Card support. Hardware support still needs testing on a laptop.

## Build and test

Run these commands from this checkout with the Nix `nix-command` and
`flakes` features enabled. The first generates the Linux configuration
without compiling the kernel. The second builds the kernel and modules
together. The last runs the headless boot checks and prints the report.

```sh
nix build .#kernel-config
nix build .#kernel .#kernel-modules
cat "$(nix build --no-link --print-out-paths -L .#checks.x86_64-linux.boot)"
```

The check inspects the actual kernel configuration and ELF architecture.
It then boots the same kernel in QEMU at 64 MiB and 32 MiB with the
Pentium CPU model and MMX enabled. Each guest reports its Linux version,
CPU family and memory, then loads the matching dummy network driver and
reboots. A timeout, panic, missing driver or mismatched version fails the
check. The test uses a small program built with Linux's nolibc headers,
no disk, and no network adapter. It does not exercise Finix, the desktop,
physical PC Cards, or the Libretto BIOS. Memory readings apply to this
small test only.

## Preview updates

```sh
nix eval --impure --raw --refresh --file preview/default.nix
nix eval --json .#lib.libretto
```

The first command compares the active [Linux mainline release](https://www.kernel.org/)
and each declared public input against `kernel.json` and `flake.lock`. For final
Linux releases it also checks the pinned SHA-256 against kernel.org's published
tarball index. This checks metadata only. It does not download the kernel,
authenticate a release signature, or test whether the kernel boots.

The second command shows the selected target and kernel pin.

## GitHub Actions

Run **Libretto kernel** manually. Leave **Build the kernel and boot it in
QEMU** unchecked for a dependency preview. Select it to run the build and
boot checks with a 45-minute limit. Both operations use a standard hosted
Ubuntu runner with read-only repository access. The workflow reports the
results in the job summary. It has no scheduled runs, publishes no binaries
and makes no changes to the pins.

The shared action in `preview/` reads the caller's pin files as data and
fetches metadata only from the public sources listed in `preview/report.nix`.
The Finix repository uses the same action at a specific commit. Until a
kernel is published, Finix reports that it is waiting. The action considers
non-draft releases marked ready for use, tagged like `v7.4` or `v7.5-rc1`.
A release candidate still needs verification before adoption.

## Local checks

```sh
nix eval --offline --json --file preview/tests.nix
nix develop -c actionlint .github/workflows/preview.yml
nix develop -c shellcheck tests/boot.sh
```

The offline tests use synthetic responses. The MIT license covers the
original files here. Upstream Linux retains its own license.
