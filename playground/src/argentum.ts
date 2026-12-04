// The MoonBit parser, built for JavaScript by `moon build --target js`.
// `read` is in ../moonbit/read.mbt, which says what it returns.
import { read as readJson } from "../../_build/js/release/build/starlivia/argentum-playground/argentum-playground.js";

export type Value =
  | { kind: "string"; value: string }
  | { kind: "boolean"; value: boolean }
  // The text of the number.
  | { kind: "number"; value: string }
  | { kind: "null" }
  // `[…]`, `{…}`, or the lines nested in `name:`.
  | { kind: "objects"; of: AgObject[] };

/** An object. `name` is null for `- value`. */
export type AgObject = {
  name: string | null;
  value: Value;
  children: AgObject[] | null;
};
export type Position = { line: number; column: number };

export type Diagnostic = {
  code: string;
  message: string;
  help: string | null;
  start: Position;
  end: Position;
  rendered: string;
};

export type Result = { document: AgObject[] } | { error: Diagnostic };

export function read(source: string): Result {
  return JSON.parse(readJson(source));
}
