#!/usr/bin/env bash
# Synthetic public metadata only. No account, token or network is needed.
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export GITHUB_OUTPUT="$work/output" GITHUB_REPOSITORY_OWNER=rcouto
export GITHUB_EVENT_NAME=workflow_dispatch GITHUB_REF=refs/heads/main
export TOKEN_CONFIGURED=true
export CACHE_KEY="example.cachix.org-1:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
metadata=$(jq -nc --arg key "$CACHE_KEY" '{
    isPublic:true, name:"example", githubUsername:"rcouto",
    uri:"https://example.cachix.org", publicSigningKeys:[$key]
}')
export metadata

curl() {
    printf '%s\n' "$metadata"
}
export -f curl
bash cache/setup/check.sh
grep -qx 'name=example' "$GITHUB_OUTPUT"
grep -Fxq "key=$CACHE_KEY" "$GITHUB_OUTPUT"

reject() {
    : > "$GITHUB_OUTPUT"
    if env "$@" bash cache/setup/check.sh 2>/dev/null || [[ -s $GITHUB_OUTPUT ]]; then
        echo 'Unexpectedly accepted a bad publishing configuration' >&2
        exit 1
    fi
}
reject GITHUB_REF=refs/heads/feature
reject GITHUB_REF=refs/tags/main
reject GITHUB_EVENT_NAME=pull_request
reject TOKEN_CONFIGURED=false
reject CACHE_KEY=
reject CACHE_KEY="$CACHE_KEY"$'\nextra-substituters = https://example.invalid'
for change in '.githubUsername = "other"' '.isPublic = false' '.name = "other"' \
    '.uri = "https://example.invalid"' '.publicSigningKeys = []'; do
    reject metadata="$(jq -c "$change" <<< "$metadata")"
done
echo 'Public cache identity and publishing gates passed.'

# Simulate the flake response and the preinstalled client. Never push.
mkdir -p "$work/bin"
touch "$work/bin/cachix"
chmod +x "$work/bin/cachix"
export work
nix() {
    case "$1" in
        eval) printf '%s\n' "$fixture" ;;
        path-info) [[ ${missing:-} != 1 ]] ;;
        build) printf '%s\n' "$work" ;;
        *) exit 1 ;;
    esac
}
export -f nix
export GITHUB_REPOSITORY=rcouto/libretto-kernel
export fixture
fixture='{"boot":"/nix/store/00000000000000000000000000000000-initrd",
          "image":"/nix/store/11111111111111111111111111111111-linux",
          "config":"/nix/store/22222222222222222222222222222222-config",
          "modules":"/nix/store/33333333333333333333333333333333-modules"}'
check_paths() {
    : > "$GITHUB_OUTPUT"
    bash cache/publish/targets.sh
    grep -Fxq "paths=$(jq -r '[.[]] | join(" ")' <<< "$fixture")" "$GITHUB_OUTPUT"
}
reject_paths() {
    : > "$GITHUB_OUTPUT"
    if env "$@" bash cache/publish/targets.sh 2>/dev/null || [[ -s $GITHUB_OUTPUT ]]; then
        echo 'Unexpectedly accepted incorrect store paths' >&2
        exit 1
    fi
}
check_paths
reject_paths GITHUB_REPOSITORY=other/project
reject_paths missing=1
for change in 'del(.modules)' '.boot = .config' '.boot = "/tmp/wrong"' \
    '.config += "\ninjected=name"' '.extra = .boot'; do
    reject_paths fixture="$(jq -c "$change" <<< "$fixture")"
done

export GITHUB_REPOSITORY=rcouto/libretto-finix
reject_paths
fixture='{"compiler":"/nix/store/00000000000000000000000000000000-compiler",
          "finit":"/nix/store/11111111111111111111111111111111-finit",
          "plugin":"/nix/store/22222222222222222222222222222222-plugin"}'
check_paths
reject_paths fixture="$(jq -c 'del(.compiler)' <<< "$fixture")"
echo 'Package selection checks passed.'
