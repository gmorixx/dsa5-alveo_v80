#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

cd "$(dirname "$0")/.."
url=https://github.com/Xilinx/amr.git
dir=external/amr
rev=$(awk '$1 == "AMR" {print $2}' revisions.lock)
if [[ ! $rev =~ ^[0-9a-f]{40}$ ]]; then
    echo "Expected one AMR commit ID in revisions.lock" >&2
    exit 1
fi

if [[ ! -e $dir ]]; then
    mkdir -p external
    git clone --no-checkout "$url" "$dir"
    git -C "$dir" checkout --detach "$rev"
elif [[ ! -d $dir/.git ]] || [[ $(git -C "$dir" config --get remote.origin.url) != "$url" ]]; then
    echo "Unexpected checkout at $dir. Move it aside before running make amr." >&2
    exit 1
fi

changes=$(git -C "$dir" status --porcelain)
if [[ -n $changes ]]; then
    echo "Local changes in $dir. Save them elsewhere before running make amr." >&2
    exit 1
fi
if [[ $(git -C "$dir" rev-parse HEAD) != "$rev" ]]; then
    if ! git -C "$dir" cat-file -e "$rev^{commit}" 2>/dev/null; then
        git -C "$dir" fetch origin "$rev"
    fi
    git -C "$dir" checkout --detach "$rev"
fi
test "$(git -C "$dir" rev-parse HEAD)" = "$rev"
echo "AMR $rev ($dir)"
