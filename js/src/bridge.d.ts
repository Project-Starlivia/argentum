// The types of bridge.js, which `pnpm moon` copies here from the MoonBit
// build. ../moonbit/bridge.mbt says what each one returns.
import type { AgDiagnostic, AgDocument, AgResult, AgWriteError } from "./index.ts";

export function parse(source: string): AgResult<AgDocument, AgDiagnostic>;
export function stringify(tree: unknown): AgResult<string, AgWriteError> | { notTree: string };
export function renderError(
  error: unknown,
  text: string,
  path: unknown,
): { text: string } | { notError: string };
