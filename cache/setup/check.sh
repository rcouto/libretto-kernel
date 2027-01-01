#!/usr/bin/env bash
set -euo pipefail

if [[ $GITHUB_EVENT_NAME != workflow_dispatch || $GITHUB_REF != refs/heads/main ||
      $GITHUB_REPOSITORY_OWNER != rcouto || $TOKEN_CONFIGURED != true ]]; then
    echo 'Publishing requires a manual run on main and a configured Cachix token.' >&2
    exit 1
fi

# Accept exactly one key. Never interpolate unchecked settings into nix.conf.
if [[ ! $CACHE_KEY =~ ^([a-z0-9][a-z0-9-]{0,62})\.cachix\.org-[0-9]+:[A-Za-z0-9+/]{43}=$ ]]; then
    echo 'Set CACHIX_PUBLIC_KEY to the dedicated public cache signing key.' >&2
    exit 1
fi
name=${BASH_REMATCH[1]}
curl --fail --silent --show-error --max-time 30 "https://app.cachix.org/api/v1/cache/$name" |
    jq -e --arg owner "$GITHUB_REPOSITORY_OWNER" --arg name "$name" --arg key "$CACHE_KEY" '
        .isPublic == true and .githubUsername == $owner and .name == $name and
        .uri == ("https://" + $name + ".cachix.org") and
        (.publicSigningKeys | index($key) != null)
    ' > /dev/null || {
        echo 'The public Cachix owner, URL or signing key did not match.' >&2
        exit 1
    }
printf 'name=%s\nkey=%s\n' "$name" "$CACHE_KEY" >> "$GITHUB_OUTPUT"
