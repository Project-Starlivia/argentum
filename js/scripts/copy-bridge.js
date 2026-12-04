// Copies the MoonBit build to where index imports it from: src, or the
// folder named on the command line.
import { copyFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
const built = join(
  root,
  "../_build/js/release/build/starlivia/argentum-js/argentum-js.js",
);
const to = join(root, process.argv[2] ?? "src");

mkdirSync(to, { recursive: true });
copyFileSync(built, join(to, "bridge.js"));
