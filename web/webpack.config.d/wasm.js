// Rive loads its wasm from a CDN unless told otherwise. Emitting it as a file keeps the site self-contained.
config.module.rules.push({ test: /\.wasm$/, type: "asset/resource" });
