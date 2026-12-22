// Checks that the native and WASM builds of the core give the same results.
// Usage: node scripts/compare-wasm.mjs
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const options = { cwd: fileURLToPath(new URL("..", import.meta.url)), encoding: "utf8" };
const cargo = (...args) => execFileSync("cargo", args, { ...options, stdio: ["ignore", "pipe", "inherit"] });

const native = cargo("run", "--quiet", "--release", "-p", "slime-hashes").trim().split("\n");
cargo("build", "--quiet", "--release", "-p", "slime-hashes", "--lib", "--target", "wasm32-unknown-unknown");
const wasm = readFileSync(`${options.cwd}/target/wasm32-unknown-unknown/release/slime_hashes.wasm`);
const { case_count, case_hash } = (await WebAssembly.instantiate(wasm)).instance.exports;

let failed = case_count() !== native.length;
if (failed) console.error(`native ran ${native.length} cases, WASM has ${case_count()}`);
native.forEach((line, index) => {
  const expected = line.slice(0, 16);
  const name = line.slice(17);
  const actual = BigInt.asUintN(64, case_hash(index)).toString(16).padStart(16, "0");
  const same = actual === expected;
  console.log(`${same ? "same     " : "DIFFERENT"} ${name}: native ${expected}, WASM ${actual}`);
  failed ||= !same;
});
process.exit(failed ? 1 : 0);
