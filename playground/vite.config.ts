import { fileURLToPath } from "node:url";
import { defineConfig } from "vite";

export default defineConfig({
  // Relative, so the page can be served from any folder (GitHub Pages serves
  // it from /<repository>/).
  base: "./",
  resolve: {
    alias: {
      // The tree-sitter grammar: its wasm and its queries.
      "@grammar":
        process.env.ARGENTUM_GRAMMAR ??
        fileURLToPath(new URL("../tree-sitter-argentum", import.meta.url)),
    },
  },
  server: {
    // The parser and the grammar are read from outside this folder.
    fs: { allow: [".."] },
  },
});
