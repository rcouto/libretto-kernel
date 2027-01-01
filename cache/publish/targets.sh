#!/usr/bin/env bash
set -euo pipefail

case "$GITHUB_REPOSITORY" in
    rcouto/libretto-kernel)
        check=boot
        expected='["boot","config","image","modules"]'
        ;;
    rcouto/libretto-finix)
        check=finit
        expected='["compiler","finit","plugin"]'
        ;;
    *) echo 'Unknown project' >&2; exit 1 ;;
esac
roots=$(nix eval --offline --json ".#checks.x86_64-linux.$check.exportRoots")
paths=$(jq -er --argjson expected "$expected" '
    select(keys == $expected and ([.[]] | unique | length) == ($expected | length))
    | map(select(test("^/nix/store/[a-z0-9]{32}-[a-zA-Z0-9+._?=-]+\\z")))
    | select(length == ($expected | length)) | join(" ")
' <<< "$roots")
read -r -a outputs <<< "$paths"
# The Cachix CLI can skip invalid paths with a warning. Fail before any push.
nix path-info --offline "${outputs[@]}" > /dev/null
client=$(nix build --no-link --no-write-lock-file --print-out-paths --max-jobs 0 --option builders '' \
    --inputs-from . 'nixpkgs-unstable#cachix^bin')
test -x "$client/bin/cachix"
printf 'paths=%s\nclient=%s\n' "$paths" "$client" >> "$GITHUB_OUTPUT"
