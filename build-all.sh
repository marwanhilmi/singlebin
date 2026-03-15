#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"

echo "=== Building Bun ==="
bash "$ROOT/bun/build.sh"

echo ""
echo "=== Building Deno ==="
bash "$ROOT/deno/build.sh"

echo ""
echo "=== Building Node.js (tsdown) ==="
bash "$ROOT/node/build.sh"

echo ""
echo "=== All builds complete ==="
