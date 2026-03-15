#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
rm -rf dist build
mkdir -p dist

# Baseline
echo "  Building baseline..."
npx --yes tsdown cli.ts --exe --no-clean
mv build/cli dist/cli
rm -rf build
echo "Built: dist/cli ($(du -h dist/cli | cut -f1 | xargs))"

# With V8 code cache (faster startup)
echo "  Building with useCodeCache..."
npx --yes tsdown cli.ts --exe --config tsdown.codecache.json --no-clean
mv build/cli dist/cli-codecache
rm -rf build
echo "Built: dist/cli-codecache ($(du -h dist/cli-codecache | cut -f1 | xargs))"
