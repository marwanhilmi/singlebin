#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p dist

# Baseline
bun build ./cli.ts --compile --outfile dist/cli
echo "Built: dist/cli ($(du -h dist/cli | cut -f1 | xargs))"

# Minified
bun build ./cli.ts --compile --minify --outfile dist/cli-minify
echo "Built: dist/cli-minify ($(du -h dist/cli-minify | cut -f1 | xargs))"

# Bytecode (pre-compiled to JSC bytecode, faster startup)
bun build ./cli.ts --compile --bytecode --outfile dist/cli-bytecode
echo "Built: dist/cli-bytecode ($(du -h dist/cli-bytecode | cut -f1 | xargs))"

# Production: minify + bytecode + sourcemap
bun build ./cli.ts --compile --minify --bytecode --sourcemap --outfile dist/cli-production
echo "Built: dist/cli-production ($(du -h dist/cli-production | cut -f1 | xargs))"

# Smol: reduced memory mode
bun build ./cli.ts --compile --compile-exec-argv="--smol" --outfile dist/cli-smol
echo "Built: dist/cli-smol ($(du -h dist/cli-smol | cut -f1 | xargs))"
