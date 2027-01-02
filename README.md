# Libretto kernel

Build one upstream Linux mainline kernel for the Toshiba Libretto 100CT
(Pentium MMX) with Nix. The build host is x86_64 Linux. The kernel and
its matching modules target 32-bit x86. The Linux configuration starts
from `tinyconfig` with Pentium MMX, IDE, ext4, PS/2, NeoMagic and Toshiba
ToPIC PC Card support. Legacy IDE is built in. The VESA DRM driver exposes
a BIOS-selected linear framebuffer to the console and graphical clients.
It provides no NeoMagic acceleration. Hardware support still needs testing on a laptop.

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
CPU family and memory. It checks for a DRM card and framebuffer with
standard VGA in VESA mode 0x311, takes a file lock, opens an inotify
descriptor, then loads the matching dummy network driver and reboots.
A timeout, panic, missing driver or mismatched version fails the check.
The test uses a small program built with Linux's nolibc headers,
no disk, and no network adapter. It does not exercise legacy IDE, Finix,
the desktop, physical PC Cards, or the Libretto BIOS. Memory readings
apply to this small test only.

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

Run **Libretto kernel** manually. Leave both options off for a dependency
preview. Select **Build the kernel and boot it in QEMU** to run the build
and boot checks with a 45-minute limit. Both operations use a standard hosted
Ubuntu runner with read-only repository access. The workflow reports the
results in the job summary. Neither option uploads binaries. There are no
scheduled runs or automatic pin updates.

The shared action in `preview/` reads the caller's pin files as data and
fetches metadata only from the public sources listed in `preview/report.nix`.
The Finix repository uses the same action at a specific commit. Until a
kernel is published, Finix reports that it is waiting. The action considers
non-draft releases marked ready for use, tagged like `v7.4` or `v7.5-rc1`.
A release candidate still needs verification before adoption.

## Publish tested Nix outputs

The manual **Build, test and publish to Cachix on main** option runs the
existing build and checks once on `main`. It takes precedence over the
ordinary build option. Other branches and tags cannot enter the publish
job. Previews and ordinary builds do not have cache write access.

Before using it, create a public Cachix cache owned by `rcouto` with
managed signing. Use the same dedicated cache for both Libretto projects.
In each repository configure a GitHub environment named `cachix`, restrict
deployments to the `main` branch only, and allow no tags. Set the environment
variable `CACHIX_PUBLIC_KEY` to the cache's own public signing key from the
Cachix dashboard. Set the environment secret `CACHIX_AUTH_TOKEN` to a
separate write token scoped to this cache. Keep it out of repository secrets.
The public key identifies the cache. Only the push step receives the token.

The job checks the cache owner, URL and public signing key before building.
It can reuse signed packages from earlier runs. After the checks pass it
pushes the kernel, matching modules, configuration and test ramdisk
and their dependencies. It then requests these outputs in an empty Nix
store with all builds disabled. The project outputs must carry the selected
Cachix signature. Dependencies may also come from the standard Nix cache.
The job compares the entire set of paths, hashes, sizes and references to
the original build and reports the verified store paths.

A failed download check can leave uploaded paths in Cachix. Inspect the
failure before starting another run. A cache entry can be evicted. This
job does not create a GitHub release or a bootable disk image.

## Local checks

```sh
nix eval --offline --json --file preview/tests.nix
nix develop -c actionlint .github/workflows/preview.yml
nix develop -c shellcheck tests/*.sh cache/*/*.sh
bash tests/cache.sh
```

The offline tests use synthetic responses. The MIT license covers the
original files here. Upstream Linux retains its own license.
