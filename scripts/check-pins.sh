#!/usr/bin/env bash
# Fails unless every third-party action is pinned to a full commit SHA with a
# version comment ("uses: owner/repo@<40 hex> # vX.Y.Z"), and every copy of
# the gitleaks checksum agrees. Local "./" workflows and the <sha> placeholder
# in templates/ are the only exceptions.
set -euo pipefail
cd "$(dirname "$0")/.."

status=0
while IFS= read -r line; do
    file="${line%%:*}"
    rest="${line#*:}"
    num="${rest%%:*}"
    ref="$(sed -E 's/.*uses:[[:space:]]*//' <<<"${rest#*:}")"
    case "$ref" in
        ./*) continue ;;
        bastian-red/ci-workflows/*@\<sha\>*) [[ "$file" == templates/* ]] && continue ;;
    esac
    if ! grep -Eq '^[^@[:space:]]+@[0-9a-f]{40}[[:space:]]+#[[:space:]]*v[0-9]' <<<"$ref"; then
        echo "$file:$num: not pinned to a commit SHA with a version comment: $ref" >&2
        status=1
    fi
done < <(grep -rnE '^[[:space:]-]*uses:' .github/workflows templates)

mapfile -t sums < <(grep -rhoE 'GITLEAKS_SHA256: "?[0-9a-f]{64}|default: "[0-9a-f]{64}"' .github/workflows | grep -oE '[0-9a-f]{64}' | sort -u)
if [ "${#sums[@]}" -ne 1 ]; then
    echo "gitleaks SHA256 differs between workflows: ${sums[*]}" >&2
    status=1
fi

[ "$status" -eq 0 ] && echo "all actions pinned by SHA; one gitleaks checksum"
exit "$status"
