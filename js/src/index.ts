// Argentum for TypeScript. The reading and the writing are the MoonBit ones:
// ../moonbit/bridge.mbt says what `bridge` gives and takes.
//
// The types are the ones of ../../src/types.mbt, with `Ag` in front, but for a
// number: a value is a value of JavaScript, and what a `number` does not hold
// is beside it, in `exact`.
import * as bridge from "./bridge.js";

// ---------------------------------------------------------------- the tree

/**
 * The value of an object. `[a, b]`, `{x: 1}` and the lines nested in `name:`
 * are objects.
 *
 * A number is a `number` of JavaScript: `inf` is `Infinity`, and `nan` is
 * `NaN`. A number that a `number` does not hold is the nearest one, and the
 * object has what was written in `exact`.
 */
export type AgValue = string | boolean | number | null | AgObject[];

/** An object: `name: value`, `name:`, `name!`, or `- value`. */
export interface AgObject {
  /**
   * Not there for `- value`. The `- ` before a name changes nothing:
   * `- name: a` is the same object as `name: a`.
   */
  name?: string;
  /** What is written on the line. For `name:`, the lines nested in it. */
  value: AgValue;
  /**
   * The text of the number, when `value` is a number that a `number` does not
   * hold: `9007199254740993`, `0.1000000000000000000001`, `1e400`. `value` is
   * then the nearest `number`.
   *
   * `stringify` writes `exact` when it is the text of a number and `value` is
   * the nearest `number` to it. Otherwise it writes `value`: after
   * `object.value = 5`, an `exact` that is left there is not looked at.
   */
  exact?: string;
  /** The lines nested in a line that has its value on it. */
  children?: AgObject[];
}

/** What a document holds: its objects, in order. */
export type AgDocument = AgObject[];

// ---------------------------------------------------------------- errors

/** The kinds of error. They are the codes of the Errors table in SPEC.md. */
export type AgErrorCode =
  | "after-bang"
  | "bad-char"
  | "empty-list-object"
  | "indent-deep"
  | "indent-limit"
  | "indent-space"
  | "inline-bracket"
  | "inline-empty"
  | "inline-junk"
  | "inline-limit"
  | "nested-after-bang"
  | "nested-none"
  | "no-space"
  | "not-an-object"
  | "quote-bare"
  | "quote-escape"
  | "quote-unclosed";

/**
 * A place in a file. `line` and `column` are counted from 1. A column counts
 * UTF-16 code units, as a string does.
 */
export interface AgPosition {
  line: number;
  column: number;
}

/** Why a file could not be read. `message` says what is wrong. */
export class AgParseError extends Error {
  /** The kind of error. */
  readonly code: AgErrorCode;
  /** How to write it instead, when there is something to say. */
  readonly help: string | undefined;
  /** What the error points at: from `start` up to, but not including, `end`. */
  readonly start: AgPosition;
  readonly end: AgPosition;
  readonly #rendered: string;

  /** @internal */
  constructor(wire: WireDiagnostic) {
    super(wire.message);
    this.name = "AgParseError";
    this.code = wire.code;
    this.help = wire.help ?? undefined;
    this.start = wire.start;
    this.end = wire.end;
    this.#rendered = wire.rendered;
  }

  /** The line the error is reported on, counted from 1. */
  get line(): number {
    return this.start.line;
  }

  /** The error with the line it points at, to show to a person. */
  render(): string {
    return this.#rendered;
  }
}

/** Why a tree could not be written: no `.ag` text reads back as that tree. */
export class AgWriteError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AgWriteError";
  }
}

// ---------------------------------------------------------------- reading and writing

/** Reads the text of a file. Throws `AgParseError`. */
export function parse(text: string): AgDocument {
  const result: { document: WireObject[] } | { error: WireDiagnostic } = JSON.parse(
    bridge.parse(text),
  );
  if ("error" in result) throw new AgParseError(result.error);
  return result.document.map(objectFromWire);
}

/**
 * Writes a document. A value that is objects is written in brackets when the
 * line is short, and on nested lines otherwise. Throws `AgWriteError`.
 */
export function stringify(document: AgDocument): string {
  const result: { text: string } | { error: string } = JSON.parse(
    bridge.stringify(JSON.stringify(objectsToWire(document))),
  );
  if ("error" in result) throw new AgWriteError(result.error);
  return result.text;
}

// ---------------------------------------------------------------- the tree as JSON
// As ../moonbit/tree_json.mbt writes it.

type WireNumber = { kind: "number"; value: string; double: boolean };

type WireValue =
  | { kind: "string"; value: string }
  | { kind: "boolean"; value: boolean }
  | WireNumber
  | { kind: "null" }
  | { kind: "objects"; of: WireObject[] };

type WireObject = { name: string | null; value: WireValue; children: WireObject[] | null };

type WireDiagnostic = {
  code: AgErrorCode;
  message: string;
  help: string | null;
  start: AgPosition;
  end: AgPosition;
  rendered: string;
};

/** The `number` that is nearest to the number `text` is the text of. */
function numberOfText(text: string): number {
  switch (text) {
    case "inf":
      return Infinity;
    case "-inf":
      return -Infinity;
    case "nan":
      return NaN;
    default:
      return Number(text);
  }
}

/** A `number` as it is written in a file. */
function textOfNumber(value: number): string {
  if (Number.isNaN(value)) return "nan";
  if (value === Infinity) return "inf";
  if (value === -Infinity) return "-inf";
  return String(value);
}

/** The text to write for a number: `exact`, when `value` is the nearest `number` to it. */
function textToWrite(value: number, exact: unknown): string {
  if (typeof exact === "string") {
    const read: WireNumber | null = JSON.parse(bridge.parseNumber(exact));
    if (read !== null && Object.is(numberOfText(read.value), value)) return read.value;
  }
  return textOfNumber(value);
}

function objectFromWire(wire: WireObject): AgObject {
  // The value is set below, after the name: an object is printed in that order.
  const object = (wire.name === null ? {} : { name: wire.name }) as AgObject;
  const value = wire.value;
  switch (value.kind) {
    case "string":
    case "boolean":
      object.value = value.value;
      break;
    case "number":
      object.value = numberOfText(value.value);
      if (!value.double) object.exact = value.value;
      break;
    case "null":
      object.value = null;
      break;
    case "objects":
      object.value = value.of.map(objectFromWire);
      break;
  }
  if (wire.children !== null) object.children = wire.children.map(objectFromWire);
  return object;
}

function valueToWire(object: AgObject): WireValue {
  const value = object.value;
  if (value === null) return { kind: "null" };
  if (typeof value === "string") return { kind: "string", value };
  if (typeof value === "boolean") return { kind: "boolean", value };
  if (typeof value === "number") {
    // `double` is not read on the way back: the text says it.
    return { kind: "number", value: textToWrite(value, object.exact), double: true };
  }
  if (Array.isArray(value)) return { kind: "objects", of: objectsToWire(value) };
  throw new TypeError("not a value");
}

function objectsToWire(objects: AgObject[]): WireObject[] {
  if (!Array.isArray(objects)) throw new TypeError("not an array of objects");
  return objects.map(objectToWire);
}

function objectToWire(object: AgObject): WireObject {
  if (object.name !== undefined && typeof object.name !== "string") {
    throw new TypeError("the name of an object is not a string");
  }
  return {
    name: object.name ?? null,
    value: valueToWire(object),
    children: object.children === undefined ? null : objectsToWire(object.children),
  };
}
