// The types of bridge.js, which `pnpm moon` copies here from the MoonBit
// build. ../moonbit/bridge.mbt says what each one returns.
export function parse(source: string): string;
export function stringify(tree: string): string;
export function parseNumber(text: string): string;
export function numberFromDouble(value: number): string;
