#!/usr/bin/env bash
# Pull explicitly requested outputs into a fresh store, without any builder.
set -euo pipefail

cache=$1
key=$2
shift 2
(( $# > 0 ))
work=$(mktemp -d)
trap 'find "$work" -type d -exec chmod u+w {} +; rm -rf -- "$work"' EXIT
store="local?root=$work/store"
# Do not reuse the builder's negative narinfo lookups from before publication.
export XDG_CACHE_HOME="$work/metadata"
upstream=$(nix config show trusted-public-keys | tr ' ' '\n' | grep '^cache.nixos.org-1:')
nix build --no-link --store "$store" --max-jobs 0 --option builders '' \
    --option substituters "$cache https://cache.nixos.org" \
    --option trusted-public-keys "$key $upstream" --option require-sigs true "$@"

# The project outputs themselves must carry the selected cache's signature.
nix store verify --store "$store" --offline --sigs-needed 1 \
    --option trusted-public-keys "$key" "$@"

describe() {
    nix path-info --recursive --offline --json --json-format 1 "$@" |
        jq -eS 'with_entries(.value |= {narHash, narSize, references: (.references | sort)})'
}
describe "$@" > "$work/expected"
describe --store "$store" "$@" > "$work/actual"
cmp "$work/expected" "$work/actual"
{
    echo '## Verified Cachix downloads'
    printf -- '- %s\n' "$@"
    printf -- '- Including dependencies, %s paths and %s NAR bytes\n' \
        "$(jq length "$work/actual")" "$(jq '[.[].narSize] | add' "$work/actual")"
} | tee -a "$GITHUB_STEP_SUMMARY"
