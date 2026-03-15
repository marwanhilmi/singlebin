#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p dist
deno compile --allow-read --allow-env --allow-sys -o dist/cli cli.ts
echo "Built: dist/cli ($(du -h dist/cli | cut -f1 | xargs))"
