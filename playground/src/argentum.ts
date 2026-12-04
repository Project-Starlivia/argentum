// The MoonBit parser, built for JavaScript by `moon build --target js`.
// `read` is in ../moonbit/read.mbt, which says what it returns.
import { read as readJson } from "../../_build/js/release/build/starlivia/argentum-playground/argentum-playground.js";

export type Value =
  | { kind: "string"; value: string }
  | { kind: "boolean"; value: boolean }
  // The text of the number.
  | { kind: "number"; value: string }
  | { kind: "null" }
  | { kind: "inline list"; of: Value[] }
  | { kind: "inline objects"; of: Pair[] };

export type Pair = { kind: "pair"; name: string; value: Value };

export type Nested =
  | { kind: "nested list"; of: ListObject[] }
  | { kind: "nested objects"; of: NamedObject[] };

/** An object. `list` is true when it is written after `- `. */
export type NamedObject = {
  kind: "object";
  list: boolean;
  name: string;
  value: Value | Nested;
  children: Nested | null;
};

export type ValueObject = {
  kind: "value object";
  value: Value;
  children: Nested | null;
};

export type ListObject = NamedObject | ValueObject;

export type Position = { line: number; column: number };

export type Diagnostic = {
  code: string;
  message: string;
  help: string | null;
  start: Position;
  end: Position;
  rendered: string;
};

export type Result =
  | { document: ListObject[]; written: string }
  | { document: ListObject[]; writeError: string }
  | { error: Diagnostic };

export function read(source: string): Result {
  return JSON.parse(readJson(source));
}
