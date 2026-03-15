# Single Binary Compilation: Bun vs Deno vs Node.js

Comparing standalone executable compilation across JS/TS runtimes.

| Runtime     | Tool                            | Build  |
| ----------- | ------------------------------- | ------ |
| **Bun**     | `bun build --compile`           | 1-step |
| **Deno**    | `deno compile`                  | 1-step |
| **Node.js** | `tsdown --exe` (wraps Node SEA) | 1-step |

## Quick Start

```bash
./build-all.sh                            # build all binaries
./bench/run.sh --json > bench/results.json # benchmark → JSON
open bench/report.html                     # view HTML report
```

## Requirements

- [Bun](https://bun.sh) >= 1.3 | [Deno](https://deno.land) >= 2.6 | [Node.js](https://nodejs.org) >= 25.7
- macOS or Linux

## Results

Run `./bench/run.sh` for markdown or `--json` for structured data. See [bench/results.md](bench/results.md) or open [bench/report.html](bench/report.html).

### Size & Startup

| Runtime | Size     | Startup (median) |
| ------- | -------- | ---------------- |
| bun     | 58.1 MB  | 14.4ms           |
| deno    | 71.9 MB  | 22.5ms           |
| node    | 126.1 MB | 28.4ms           |

### Feature Tests

| Runtime | fs.read | `import(.ts)` | `import(.js)` |
| ------- | ------- | ------------- | ------------- |
| bun     | PASS    | PASS          | PASS          |
| deno    | PASS    | FAIL          | PASS          |
| node    | PASS    | FAIL          | FAIL          |

All compiled runtimes can read external files via `fs.readFile` (outside the executable bundle). For dynamic `import()`:

- **Bun** embeds its TS transpiler — full `.ts` + `.js` support
- **Deno** strips the transpiler — `.js` only support
- **Node SEA** restricts `import()` to builtins ([docs](https://nodejs.org/api/single-executable-applications.html)). `module.createRequire()` works as a workaround for both `.ts` and `.js`.

### Optimization Variants

| Bun Variant    | Flags                             | Effect                 |
| -------------- | --------------------------------- | ---------------------- |
| `--bytecode`   | `--bytecode`                      | ~17% faster startup    |
| `--production` | `--minify --bytecode --sourcemap` | Recommended prod build |
| `--smol`       | `--compile-exec-argv="--smol"`    | Lower memory usage     |

| Node Variant  | seaConfig            | Effect                                            |
| ------------- | -------------------- | ------------------------------------------------- |
| `--codecache` | `useCodeCache: true` | Startup improvement (marginal for simple example) |

## Project Structure

```
singlebin/
├── bun/cli.ts + build.sh         # Bun (baseline + 4 optimized variants)
├── deno/cli.ts + build.sh        # Deno
├── node/cli.ts + build.sh        # Node via tsdown (baseline + codecache)
├── shared/                       # test-data.json, plugin.ts, plugin.js
├── build-all.sh
└── bench/
    ├── run.sh                    # --json flag for structured output
    ├── report.html               # HTML report (auto-loads results.json)
    ├── results.json              # generated
    └── results.md                # generated
```

## Build Commands

```bash
# Bun
bun build ./cli.ts --compile --outfile dist/cli
bun build ./cli.ts --compile --minify --bytecode --sourcemap --outfile dist/cli-production

# Deno
deno compile --allow-read --allow-env --allow-sys -o dist/cli cli.ts

# Node (tsdown)
npx tsdown cli.ts --exe
npx tsdown cli.ts --exe --config tsdown.codecache.json  # with V8 code cache
```

## License

MIT
