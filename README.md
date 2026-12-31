# Libretto kernel

This repository tracks a single upstream Linux mainline release for the Toshiba
Libretto 100CT (Pentium MMX). It currently provides a read-only dependency
preview. It does not build a kernel or change any pins.

## Preview updates

Run these commands from the root of the `libretto-kernel` checkout with Nix
and its `nix-command` and `flakes` features enabled.

```sh
nix eval --impure --raw --refresh --file preview/default.nix
nix eval --json .#lib.libretto
```

The first command compares the active [Linux mainline release](https://www.kernel.org/)
and each declared public input against `kernel.json` and `flake.lock`. For final
Linux releases it also checks the pinned SHA-256 against kernel.org's published
tarball index. This checks metadata only. It does not download the kernel,
authenticate a release signature, or test whether the kernel boots.

The second command shows the selected target and kernel pin. The development
shell and formatter run on x86_64 Linux. The Libretto target is 32-bit i586.

## GitHub Actions

Run **Preview dependencies** manually on the default branch. The report
appears in the job summary. The workflow has read-only access. The shared
action in `preview/` reads the caller's pin files as data and fetches metadata
only from the public sources listed in `preview/report.nix`.

The Finix repository uses the same action at a specific commit. Until a
kernel is published, Finix reports that it is waiting. The action considers
non-draft releases marked ready for use, tagged like `v7.4` or `v7.5-rc1`.
A release candidate still needs verification before adoption.

## Local checks

```sh
nix eval --offline --json --file preview/tests.nix
nix develop -c actionlint .github/workflows/preview.yml
```

The offline tests use synthetic responses. The MIT license covers the
original files here. Upstream Linux retains its own license.
