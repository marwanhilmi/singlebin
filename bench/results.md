# Single Binary Compilation Benchmark

- Date: 2026-03-15 04:45 UTC
- Platform: Darwin arm64
- Runs per test: 50

## Binary Size

| Runtime | Size (bytes) | Size    |
| ------- | ------------ | ------- |
| bun     | 60,953,744   | 58.1MB  |
| deno    | 75,452,658   | 71.9MB  |
| node    | 132,291,600  | 126.1MB |

## Startup Time (`--help`, 50 runs)

| Runtime | Mean (ms) | Median (ms) | Min (ms) | Max (ms) | Stddev | P95 (ms) |
| ------- | --------- | ----------- | -------- | -------- | ------ | -------- |
| bun     | 14.83     | 14.30       | 13.12    | 19.20    | 1.41   | 17.67    |
| deno    | 22.76     | 22.20       | 20.92    | 27.80    | 1.46   | 25.46    |
| node    | 28.19     | 28.01       | 26.45    | 32.04    | 1.21   | 30.71    |

## Startup + File Read (`--file`, 50 runs)

| Runtime | Mean (ms) | Median (ms) | Min (ms) | Max (ms) | Stddev | P95 (ms) |
| ------- | --------- | ----------- | -------- | -------- | ------ | -------- |
| bun     | 15.43     | 15.11       | 13.73    | 19.48    | 1.27   | 18.51    |
| deno    | 22.85     | 22.66       | 21.60    | 25.22    | 0.81   | 24.44    |
| node    | 29.57     | 29.35       | 27.49    | 32.33    | 1.25   | 31.67    |

## External File Read Test

| Runtime | Relative path | `/tmp` absolute | `~/` expansion |
| ------- | ------------- | --------------- | -------------- |
| bun     | PASS          | PASS            | PASS           |
| deno    | PASS          | PASS            | PASS           |
| node    | PASS          | PASS            | PASS           |

## Dynamic Import (`await import()`)

| Runtime | `.ts` | `.js` |
| ------- | ----- | ----- |
| bun     | PASS  | PASS  |
| deno    | FAIL  | PASS  |
| node    | FAIL  | FAIL  |

> **Note:** Node SEA `import()` only resolves built-in modules ([docs](https://nodejs.org/api/single-executable-applications.html)).
> As a workaround, `module.createRequire()` can load both `.ts` and `.js` from the filesystem.

---

## Optimization Variants

### Bun

| Variant    | Flags                             | Size   | Startup Mean (ms) | Startup Median (ms) |
| ---------- | --------------------------------- | ------ | ----------------- | ------------------- |
| baseline   | `(none)`                          | 58.1MB | 13.99             | 14.01               |
| minify     | `--minify`                        | 58.1MB | 13.87             | 13.68               |
| bytecode   | `--bytecode`                      | 58.1MB | 14.19             | 13.92               |
| production | `--minify --bytecode --sourcemap` | 58.1MB | 13.97             | 13.93               |
| smol       | `--compile-exec-argv=--smol`      | 58.1MB | 14.09             | 14.00               |

### Node (tsdown seaConfig)

| Variant   | Config               | Size    | Startup Mean (ms) | Startup Median (ms) |
| --------- | -------------------- | ------- | ----------------- | ------------------- |
| baseline  | `(none)`             | 126.1MB | 28.52             | 28.17               |
| codecache | `useCodeCache: true` | 126.1MB | 28.60             | 28.27               |

---

## Runtime Versions

| Runtime | Version                                 |
| ------- | --------------------------------------- |
| bun     | 1.3.10                                  |
| deno    | 2.6.8                                   |
| node    | v25.8.1                                 |
| tsdown  | tsdown/0.21.2 darwin-arm64 node-v25.8.1 |
