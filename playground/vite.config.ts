import { defineConfig } from "vite";

export default defineConfig({
  // Relative, so the page can be served from any folder (GitHub Pages serves
  // it from /<repository>/).
  base: "./",
  server: {
    // The parser and the cases are read from outside this folder.
    fs: { allow: [".."] },
  },
});
