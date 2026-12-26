// Runs bench.c, built for WebAssembly: node run_wasm.mjs bench.wasm [things] [frames] [which]
import { readFileSync } from 'node:fs';
import { WASI } from 'node:wasi';
const [, , file, ...args] = process.argv, wasi = new WASI({ version: 'preview1', args: ['bench', ...args], returnOnExit: true });
const { instance } = await WebAssembly.instantiate(readFileSync(file), wasi.getImportObject());
wasi.start(instance);
