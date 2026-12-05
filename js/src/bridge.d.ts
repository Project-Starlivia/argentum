// The types of bridge.js, which `pnpm moon` copies here from the MoonBit
// build. ../moonbit/bridge.mbt says what each one returns.
import type { AgErrorCode, AgObject, AgPosition } from "./index.ts";

/** An error as ../moonbit/bridge.mbt makes it. */
export interface Diagnostic {
  code: AgErrorCode;
  message: string;
  help?: string;
  start: AgPosition;
  end: AgPosition;
  rendered: string;
}

export function parse(source: string): { document: AgObject[] } | { error: Diagnostic };
export function stringify(
  tree: unknown,
): { text: string } | { error: string } | { notTree: string };
