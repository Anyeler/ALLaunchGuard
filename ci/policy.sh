#!/usr/bin/env bash
set -euo pipefail
if command -v actionlint >/dev/null && [[ -z "${GITHUB_ACTIONS:-}" ]]; then
  actionlint
else
  tmp=$(mktemp -d)
  curl -fsSL --retry 3 --max-time 120 -o "$tmp/lint.tgz" \
    https://github.com/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz
  echo "8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8  $tmp/lint.tgz" | sha256sum -c -
  tar -xzf "$tmp/lint.tgz" -C "$tmp" actionlint
  "$tmp/actionlint"
fi
python3 -B -m unittest discover -v -s ci
ruby ci/workflows.rb
