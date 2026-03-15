import { readFileSync } from "node:fs"
import { resolve } from "node:path"
import { homedir } from "node:os"
import { pathToFileURL } from "node:url"

function expandPath(p: string): string {
  if (p.startsWith("~/") || p === "~") {
    return resolve(homedir(), p.slice(2))
  }
  return resolve(p)
}

interface Args {
  file: string
  env: string
  importPath: string | null
  help: boolean
}

function parseArgs(argv: string[]): Args {
  let file = "../shared/test-data.json"
  let env = "HOME"
  let importPath: string | null = null
  let help = false

  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--help" || argv[i] === "-h") {
      help = true
    } else if (argv[i] === "--file" && i + 1 < argv.length) {
      file = argv[++i]
    } else if (argv[i] === "--env" && i + 1 < argv.length) {
      env = argv[++i]
    } else if (argv[i] === "--import" && i + 1 < argv.length) {
      importPath = argv[++i]
    }
  }

  return { file, env, importPath, help }
}

function printHelp(): void {
  console.log(`Usage: cli [OPTIONS]

Options:
  --file <path>     File to read (default: ../shared/test-data.json)
  --env <VAR>       Environment variable to read (default: HOME)
  --import <path>   Dynamically import a .ts file from the filesystem
  --help, -h        Show this help message`)
}

const args = parseArgs(process.argv.slice(2))

if (args.help) {
  printHelp()
  process.exit(0)
}

console.log("=== Single Binary Test CLI ===")
console.log(`Runtime:  node`)
console.log(`Platform: ${process.platform} ${process.arch}`)
console.log(`CWD:      ${process.cwd()}`)
console.log(`Binary:   ${process.execPath}`)
console.log(`Args:     ${process.argv.slice(2).join(" ")}`)
console.log()

// Environment variable
const envValue = process.env[args.env] ?? "(not set)"
console.log(`ENV[${args.env}] = ${envValue}`)
console.log()

// External file read
const filePath = expandPath(args.file)
const t0 = performance.now()
let contents: string
try {
  contents = readFileSync(filePath, "utf-8")
} catch (err: any) {
  console.error(`Failed to read file: ${filePath}`)
  console.error(`Error: ${err.message}`)
  process.exit(1)
}
const t1 = performance.now()
const elapsed = (t1 - t0).toFixed(2)

console.log(`File read: ${args.file} (${Buffer.byteLength(contents)} bytes, ${elapsed}ms)`)

// JSON parse
try {
  const parsed = JSON.parse(contents)
  const keys = Object.keys(parsed)
  console.log(`Parsed JSON keys: ${JSON.stringify(keys)}`)
  console.log()
  console.log("Contents:")
  console.log(JSON.stringify(parsed, null, 2))
} catch {
  console.log()
  console.log("Contents (not valid JSON):")
  console.log(contents)
}

// Dynamic import of external .ts file
async function tryDynamicImport(importPath: string) {
  console.log()
  const importFullPath = expandPath(importPath)
  const importUrl = pathToFileURL(importFullPath).href

  // Test 1: await import()
  console.log(`Dynamic import(): ${importPath}`)
  const t2 = performance.now()
  try {
    const mod = await import(importUrl)
    const t3 = performance.now()
    console.log(`Dynamic import(): PASS (${(t3 - t2).toFixed(2)}ms)`)
    console.log(`  exports: ${JSON.stringify(Object.keys(mod))}`)
    if (typeof mod.greet === "function") {
      console.log(`  greet(): ${mod.greet("singlebin")}`)
    }
  } catch (err: any) {
    const t3 = performance.now()
    console.log(`Dynamic import(): FAIL (${(t3 - t2).toFixed(2)}ms)`)
    console.log(`  error: ${err.message}`)
  }
}

async function main() {
  if (args.importPath) {
    await tryDynamicImport(args.importPath)
  }

  console.log()
  console.log("=== Done ===")
}

main()
