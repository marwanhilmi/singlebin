#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# Parse options
FORMAT="markdown"
RUNS=50
for arg in "$@"; do
  case "$arg" in
    --json) FORMAT="json" ;;
    [0-9]*) RUNS="$arg" ;;
  esac
done

TEST_FILE="$ROOT/shared/test-data.json"

now() {
  perl -MTime::HiRes=time -e 'printf "%.6f\n", time()'
}

human_size() {
  local bytes=$1
  if (( bytes >= 1048576 )); then
    echo "$(echo "scale=1; $bytes / 1048576" | bc)MB"
  elif (( bytes >= 1024 )); then
    echo "$(echo "scale=1; $bytes / 1024" | bc)KB"
  else
    echo "${bytes}B"
  fi
}

compute_stats() {
  python3 -c "
import sys
vals = sorted(float(x) for x in sys.stdin if x.strip())
n = len(vals)
mean = sum(vals) / n
median = vals[n // 2] if n % 2 else (vals[n // 2 - 1] + vals[n // 2]) / 2
mn = vals[0]
mx = vals[-1]
variance = sum((x - mean) ** 2 for x in vals) / n
stddev = variance ** 0.5
p95_idx = int(n * 0.95)
p95 = vals[min(p95_idx, n - 1)]
print(f'{mean:.2f} {median:.2f} {mn:.2f} {mx:.2f} {stddev:.2f} {p95:.2f}')
"
}

bench_timing() {
  local bin=$1 flag=$2 runs=$3
  local tmpfile
  tmpfile=$(mktemp)
  for _ in $(seq 1 "$runs"); do
    t0=$(now)
    "$bin" $flag > /dev/null 2>&1
    t1=$(now)
    echo "$(echo "($t1 - $t0) * 1000" | bc)" >> "$tmpfile"
  done
  compute_stats < "$tmpfile"
  rm "$tmpfile"
}

# ── Collect all data ────────────────────────────────────────

declare -a base_names=("bun" "deno" "node")
declare -a base_paths=("$ROOT/bun/dist/cli" "$ROOT/deno/dist/cli" "$ROOT/node/dist/cli")

declare -a base_sizes=()
declare -a base_sizes_h=()
for i in "${!base_names[@]}"; do
  s=$(stat -f%z "${base_paths[$i]}")
  base_sizes+=("$s")
  base_sizes_h+=("$(human_size "$s")")
done

# Startup
declare -a s_mean=() s_median=() s_min=() s_max=() s_stddev=() s_p95=()
echo "Benchmarking startup (--help, $RUNS runs)..." >&2
for i in "${!base_names[@]}"; do
  echo "  ${base_names[$i]}..." >&2
  stats=$(bench_timing "${base_paths[$i]}" "--help" "$RUNS")
  read -r mean median mn mx stddev p95 <<< "$stats"
  s_mean+=("$mean"); s_median+=("$median"); s_min+=("$mn")
  s_max+=("$mx"); s_stddev+=("$stddev"); s_p95+=("$p95")
done

# File read
declare -a f_mean=() f_median=() f_min=() f_max=() f_stddev=() f_p95=()
echo "Benchmarking file read (--file, $RUNS runs)..." >&2
for i in "${!base_names[@]}"; do
  echo "  ${base_names[$i]}..." >&2
  stats=$(bench_timing "${base_paths[$i]}" "--file $TEST_FILE" "$RUNS")
  read -r mean median mn mx stddev p95 <<< "$stats"
  f_mean+=("$mean"); f_median+=("$median"); f_min+=("$mn")
  f_max+=("$mx"); f_stddev+=("$stddev"); f_p95+=("$p95")
done

# Feature tests
echo '{"tmp": true}' > /tmp/singlebin-bench-test.json
HOMEFILE="$HOME/.singlebin-bench-test.json"
echo '{"home": true}' > "$HOMEFILE"

declare -a fs_rel=() fs_abs=() fs_tilde=()
echo "Testing external file reads..." >&2
for i in "${!base_names[@]}"; do
  fs_rel+=("$("${base_paths[$i]}" --file "$TEST_FILE" 2>&1 | grep -q "singlebin-test" && echo "true" || echo "false")")
  fs_abs+=("$("${base_paths[$i]}" --file /tmp/singlebin-bench-test.json 2>&1 | grep -q '"tmp"' && echo "true" || echo "false")")
  fs_tilde+=("$("${base_paths[$i]}" --file "~/.singlebin-bench-test.json" 2>&1 | grep -q '"home"' && echo "true" || echo "false")")
done
rm -f /tmp/singlebin-bench-test.json "$HOMEFILE"

declare -a imp_ts=() imp_js=()
echo "Testing dynamic imports..." >&2
for i in "${!base_names[@]}"; do
  imp_ts+=("$("${base_paths[$i]}" --file "$TEST_FILE" --import "$ROOT/shared/plugin.ts" 2>&1 | grep -q "Dynamic import(): PASS" && echo "true" || echo "false")")
  imp_js+=("$("${base_paths[$i]}" --file "$TEST_FILE" --import "$ROOT/shared/plugin.js" 2>&1 | grep -q "Dynamic import(): PASS" && echo "true" || echo "false")")
done

# Optimization variants
declare -a bun_labels=("baseline" "minify" "bytecode" "production" "smol")
declare -a bun_bins=("$ROOT/bun/dist/cli" "$ROOT/bun/dist/cli-minify" "$ROOT/bun/dist/cli-bytecode" "$ROOT/bun/dist/cli-production" "$ROOT/bun/dist/cli-smol")
declare -a bun_flags_desc=("(none)" "--minify" "--bytecode" "--minify --bytecode --sourcemap" "--compile-exec-argv=--smol")
declare -a bo_size=() bo_mean=() bo_median=()

echo "Benchmarking bun optimization variants..." >&2
for i in "${!bun_labels[@]}"; do
  bin="${bun_bins[$i]}"
  if [[ ! -f "$bin" ]]; then
    bo_size+=("0"); bo_mean+=("0"); bo_median+=("0"); continue
  fi
  echo "  ${bun_labels[$i]}..." >&2
  bo_size+=("$(stat -f%z "$bin")")
  stats=$(bench_timing "$bin" "--help" "$RUNS")
  read -r mean median _ _ _ _ <<< "$stats"
  bo_mean+=("$mean"); bo_median+=("$median")
done

declare -a node_labels=("baseline" "codecache")
declare -a node_bins=("$ROOT/node/dist/cli" "$ROOT/node/dist/cli-codecache")
declare -a node_configs_desc=("(none)" "useCodeCache: true")
declare -a no_size=() no_mean=() no_median=()

echo "Benchmarking node optimization variants..." >&2
for i in "${!node_labels[@]}"; do
  bin="${node_bins[$i]}"
  if [[ ! -f "$bin" ]]; then
    no_size+=("0"); no_mean+=("0"); no_median+=("0"); continue
  fi
  echo "  ${node_labels[$i]}..." >&2
  no_size+=("$(stat -f%z "$bin")")
  stats=$(bench_timing "$bin" "--help" "$RUNS")
  read -r mean median _ _ _ _ <<< "$stats"
  no_mean+=("$mean"); no_median+=("$median")
done

VER_BUN=$(bun --version 2>/dev/null || echo 'N/A')
VER_DENO=$(deno --version 2>/dev/null | head -1 | awk '{print $2}' || echo 'N/A')
VER_NODE=$(node --version 2>/dev/null || echo 'N/A')
VER_TSDOWN=$(npx --yes tsdown --version 2>/dev/null | head -1 || echo 'N/A')
BENCH_DATE=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
BENCH_PLATFORM="$(uname -s) $(uname -m)"

echo "" >&2
echo "Done. Writing $FORMAT report..." >&2

# ── JSON output ─────────────────────────────────────────────

if [[ "$FORMAT" == "json" ]]; then
  # Build JSON array entries for baselines
  baseline_json=""
  for i in "${!base_names[@]}"; do
    [[ -n "$baseline_json" ]] && baseline_json+=","
    pf() { [[ "$1" == "true" ]] && echo "true" || echo "false"; }
    baseline_json+="
    {
      \"name\": \"${base_names[$i]}\",
      \"size\": ${base_sizes[$i]},
      \"startup\": { \"mean\": ${s_mean[$i]}, \"median\": ${s_median[$i]}, \"min\": ${s_min[$i]}, \"max\": ${s_max[$i]}, \"stddev\": ${s_stddev[$i]}, \"p95\": ${s_p95[$i]} },
      \"fileRead\": { \"mean\": ${f_mean[$i]}, \"median\": ${f_median[$i]}, \"min\": ${f_min[$i]}, \"max\": ${f_max[$i]}, \"stddev\": ${f_stddev[$i]}, \"p95\": ${f_p95[$i]} },
      \"features\": {
        \"fsRelative\": ${fs_rel[$i]}, \"fsAbsolute\": ${fs_abs[$i]}, \"fsTilde\": ${fs_tilde[$i]},
        \"importTs\": ${imp_ts[$i]}, \"importJs\": ${imp_js[$i]}
      }
    }"
  done

  # Bun optimization variants
  bun_opt_json=""
  for i in "${!bun_labels[@]}"; do
    [[ -n "$bun_opt_json" ]] && bun_opt_json+=","
    bun_opt_json+="
      { \"name\": \"${bun_labels[$i]}\", \"flags\": \"${bun_flags_desc[$i]}\", \"size\": ${bo_size[$i]}, \"startup\": { \"mean\": ${bo_mean[$i]}, \"median\": ${bo_median[$i]} } }"
  done

  # Node optimization variants
  node_opt_json=""
  for i in "${!node_labels[@]}"; do
    [[ -n "$node_opt_json" ]] && node_opt_json+=","
    node_opt_json+="
      { \"name\": \"${node_labels[$i]}\", \"config\": \"${node_configs_desc[$i]}\", \"size\": ${no_size[$i]}, \"startup\": { \"mean\": ${no_mean[$i]}, \"median\": ${no_median[$i]} } }"
  done

  cat <<ENDJSON
{
  "meta": {
    "date": "$BENCH_DATE",
    "platform": "$BENCH_PLATFORM",
    "runs": $RUNS,
    "versions": {
      "bun": "$VER_BUN",
      "deno": "$VER_DENO",
      "node": "$VER_NODE",
      "tsdown": "$VER_TSDOWN"
    }
  },
  "baselines": [$baseline_json
  ],
  "optimizations": {
    "bun": [$bun_opt_json
    ],
    "node": [$node_opt_json
    ]
  }
}
ENDJSON
  exit 0
fi

# ── Markdown output ─────────────────────────────────────────

pf() { [[ "$1" == "true" ]] && echo "PASS" || echo "FAIL"; }

echo "# Single Binary Compilation Benchmark"
echo ""
echo "- Date: $(date -u '+%Y-%m-%d %H:%M UTC')"
echo "- Platform: $BENCH_PLATFORM"
echo "- Runs per test: $RUNS"
echo ""

echo "## Binary Size"
echo ""
echo "| Runtime | Size (bytes) | Size |"
echo "|---------|-------------|------|"
for i in "${!base_names[@]}"; do
  echo "| ${base_names[$i]} | $(printf "%'d" "${base_sizes[$i]}") | ${base_sizes_h[$i]} |"
done

echo ""
echo "## Startup Time (\`--help\`, $RUNS runs)"
echo ""
echo "| Runtime | Mean (ms) | Median (ms) | Min (ms) | Max (ms) | Stddev | P95 (ms) |"
echo "|---------|-----------|-------------|----------|----------|--------|----------|"
for i in "${!base_names[@]}"; do
  echo "| ${base_names[$i]} | ${s_mean[$i]} | ${s_median[$i]} | ${s_min[$i]} | ${s_max[$i]} | ${s_stddev[$i]} | ${s_p95[$i]} |"
done

echo ""
echo "## Startup + File Read (\`--file\`, $RUNS runs)"
echo ""
echo "| Runtime | Mean (ms) | Median (ms) | Min (ms) | Max (ms) | Stddev | P95 (ms) |"
echo "|---------|-----------|-------------|----------|----------|--------|----------|"
for i in "${!base_names[@]}"; do
  echo "| ${base_names[$i]} | ${f_mean[$i]} | ${f_median[$i]} | ${f_min[$i]} | ${f_max[$i]} | ${f_stddev[$i]} | ${f_p95[$i]} |"
done

echo ""
echo "## External File Read Test"
echo ""
echo "| Runtime | Relative path | \`/tmp\` absolute | \`~/\` expansion |"
echo "|---------|--------------|-----------------|----------------|"
for i in "${!base_names[@]}"; do
  echo "| ${base_names[$i]} | $(pf "${fs_rel[$i]}") | $(pf "${fs_abs[$i]}") | $(pf "${fs_tilde[$i]}") |"
done

echo ""
echo "## Dynamic Import (\`await import()\`)"
echo ""
echo "| Runtime | \`.ts\` | \`.js\` |"
echo "|---------|------|------|"
for i in "${!base_names[@]}"; do
  echo "| ${base_names[$i]} | $(pf "${imp_ts[$i]}") | $(pf "${imp_js[$i]}") |"
done

echo ""
echo "> **Note:** Node SEA \`import()\` only resolves built-in modules ([docs](https://nodejs.org/api/single-executable-applications.html))."
echo "> As a workaround, \`module.createRequire()\` can load both \`.ts\` and \`.js\` from the filesystem."

echo ""
echo "---"
echo ""
echo "## Optimization Variants"
echo ""

echo "### Bun"
echo ""
echo "| Variant | Flags | Size | Startup Mean (ms) | Startup Median (ms) |"
echo "|---------|-------|------|-------------------|---------------------|"
for i in "${!bun_labels[@]}"; do
  echo "| ${bun_labels[$i]} | \`${bun_flags_desc[$i]}\` | $(human_size "${bo_size[$i]}") | ${bo_mean[$i]} | ${bo_median[$i]} |"
done

echo ""
echo "### Node (tsdown seaConfig)"
echo ""
echo "| Variant | Config | Size | Startup Mean (ms) | Startup Median (ms) |"
echo "|---------|--------|------|-------------------|---------------------|"
for i in "${!node_labels[@]}"; do
  echo "| ${node_labels[$i]} | \`${node_configs_desc[$i]}\` | $(human_size "${no_size[$i]}") | ${no_mean[$i]} | ${no_median[$i]} |"
done

echo ""
echo "---"
echo ""
echo "## Runtime Versions"
echo ""
echo "| Runtime | Version |"
echo "|---------|---------|"
echo "| bun | $VER_BUN |"
echo "| deno | $VER_DENO |"
echo "| node | $VER_NODE |"
echo "| tsdown | $VER_TSDOWN |"
