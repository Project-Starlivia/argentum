// Argentum for TypeScript. The reading and the writing are the MoonBit ones:
// ../moonbit/bridge.mbt says what `bridge` gives and takes.
//
// The types are the ones of ../../src/types.mbt, with `Ag` in front. A
// string, a boolean and null are the values of JavaScript.
import * as bridge from "./bridge.js";

// ---------------------------------------------------------------- numbers

let newNumber: (text: string, double: boolean) => AgNumber;

/**
 * A number. Make one with `AgNumber.parse` or `AgNumber.fromNumber`.
 *
 * A `number` of JavaScript cannot hold every number that can be written, so
 * a number keeps its text.
 */
export class AgNumber {
  readonly #text: string;
  readonly #double: boolean;

  private constructor(text: string, double: boolean) {
    this.#text = text;
    this.#double = double;
  }

  static {
    newNumber = (text, double) => new AgNumber(text, double);
  }

  /**
   * Reads the text of a number: `0`, `-1`, `1.5`, `1e3`, and `inf`, `-inf`,
   * `nan`. `undefined` if the text does not have the form of a number.
   */
  static parse(text: string): AgNumber | undefined {
    return numberFromWire(JSON.parse(bridge.parseNumber(text)));
  }

  /** A `number` as a number. Infinity is `inf`, and NaN is `nan`. */
  static fromNumber(value: number): AgNumber {
    return numberFromWire(JSON.parse(bridge.numberFromDouble(value)))!;
  }

  /**
   * The number, when a `number` holds it: when the `number`, written back, is
   * the same number. Otherwise `undefined`.
   */
  get number(): number | undefined {
    return this.#double ? this.toNumber() : undefined;
  }

  /**
   * The number as a `number`. For a number a `number` cannot hold, it is the
   * nearest one: an infinity when the number is too large.
   */
  toNumber(): number {
    switch (this.#text) {
      case "inf":
        return Infinity;
      case "-inf":
        return -Infinity;
      case "nan":
        return NaN;
      default:
        return Number(this.#text);
    }
  }

  /** The number as it is written in a file. */
  toString(): string {
    return this.#text;
  }
}

// ---------------------------------------------------------------- the tree

/** A value that is not made of other values. */
export type AgRawValue = string | boolean | AgNumber | null;

/**
 * The value of an object: a raw value, or objects. `[a, b]`, `{x: 1}` and the
 * lines nested in `name:` are objects.
 */
export type AgValue = AgRawValue | AgObject[];

/** An object: `name: value`, `name:`, `name!`, or `- value`. */
export interface AgObject {
  /**
   * Not there for `- value`. The `- ` before a name changes nothing:
   * `- name: a` is the same object as `name: a`.
   */
  name?: string;
  /** What is written on the line. For `name:`, the lines nested in it. */
  value: AgValue;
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

function numberFromWire(wire: WireNumber | null): AgNumber | undefined {
  return wire === null ? undefined : newNumber(wire.value, wire.double);
}

function valueFromWire(wire: WireValue): AgValue {
  switch (wire.kind) {
    case "string":
    case "boolean":
      return wire.value;
    case "number":
      return newNumber(wire.value, wire.double);
    case "null":
      return null;
    case "objects":
      return wire.of.map(objectFromWire);
  }
}

function objectFromWire(wire: WireObject): AgObject {
  const value = valueFromWire(wire.value);
  const object: AgObject = wire.name === null ? { value } : { name: wire.name, value };
  if (wire.children !== null) object.children = wire.children.map(objectFromWire);
  return object;
}

function valueToWire(value: AgValue): WireValue {
  if (value === null) return { kind: "null" };
  if (typeof value === "string") return { kind: "string", value };
  if (typeof value === "boolean") return { kind: "boolean", value };
  if (value instanceof AgNumber) {
    return { kind: "number", value: value.toString(), double: value.number !== undefined };
  }
  if (Array.isArray(value)) return { kind: "objects", of: objectsToWire(value) };
  if (typeof value === "number") {
    throw new TypeError("a number of JavaScript is not a value: make one with AgNumber.fromNumber");
  }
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
    value: valueToWire(object.value),
    children: object.children === undefined ? null : objectsToWire(object.children),
  };
}