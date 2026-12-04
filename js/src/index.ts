// Argentum for TypeScript. The reading and the writing are the MoonBit ones:
// ../moonbit/bridge.mbt says what `bridge` gives and takes.
//
// The types are the ones of ../../src/types.mbt, with `Ag` in front. Two
// things are not as they are there: what holds things in order has `get` and
// `getAll`, and a string, a boolean and null are the values of JavaScript.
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
   * Reads the text of a number: `0`, `-1`, `1.5`, `1e3`. `undefined` if the
   * text does not have the form of a number.
   */
  static parse(text: string): AgNumber | undefined {
    return numberFromWire(JSON.parse(bridge.parseNumber(text)));
  }

  /** `undefined` for NaN and the infinities, which are not numbers in Argentum. */
  static fromNumber(value: number): AgNumber | undefined {
    return numberFromWire(JSON.parse(bridge.numberFromDouble(value)));
  }

  /**
   * The number, when a `number` holds it: when the `number`, written back, is
   * the same number. Otherwise `undefined`.
   */
  get number(): number | undefined {
    return this.#double ? Number(this.#text) : undefined;
  }

  /**
   * The number as a `number`. For a number a `number` cannot hold, it is the
   * nearest one: an infinity when the number is too large.
   */
  toNumber(): number {
    return Number(this.#text);
  }

  /** The number as it is written in a file. */
  toString(): string {
    return this.#text;
  }
}

// ---------------------------------------------------------------- the tree

/** A value that is not made of other values. */
export type AgRawValue = string | boolean | AgNumber | null;

/** A value written with brackets on one line: `[a, b]` or `{a: 1, b: 2}`. */
export type AgInline = AgInlineList | AgInlineObjects;

/** What is written on a line as its value. */
export type AgValue = AgRawValue | AgInline;

/** The lines nested in a line, one tab deeper. */
export type AgNested = AgNestedList | AgNestedObjects;

/** A name and its value, inside `{…}`. */
export interface AgInlinePair {
  name: string;
  value: AgValue;
}

/**
 * A line with a name.
 *
 * `name: a` has a value on the line, and may have children: the lines nested
 * in it. `name:` has no value on the line: the lines nested in it are its
 * value, and it has no children.
 */
export type AgObject =
  | { name: string; value: AgValue; children?: AgNested }
  | { name: string; value: AgNested; children?: undefined };

/** `- a`: a line of a list that has no name. */
export interface AgValueObject {
  value: AgValue;
  children?: AgNested;
}

/** A line of a list: `- name: a` or `- a`. An object is the one with a `name`. */
export type AgListObject = AgObject | AgValueObject;

/**
 * A line at the top of a file. Only there may objects and list objects be
 * written together, so each one says which it is.
 */
export type AgRootObject = { object: AgObject } | { listObject: AgListObject };

/** Things in the order they are written. It is read with `for…of`. */
class InOrder<T> implements Iterable<T> {
  readonly #of: readonly T[];

  constructor(of: Iterable<T> = []) {
    this.#of = [...of];
  }

  [Symbol.iterator](): Iterator<T> {
    return this.#of[Symbol.iterator]();
  }
}

/** Things with names, in the order they are written. */
class Named<T extends { name: string }> extends InOrder<T> {
  /** The first one with the name. */
  get(name: string): T | undefined {
    for (const one of this) if (one.name === name) return one;
    return undefined;
  }

  /** Every one with the name, in the order they are written. */
  getAll(name: string): T[] {
    return [...this].filter((one) => one.name === name);
  }
}

// Each of the four declares a field of its own, so that the types do not take
// one for another: {…} is not nested objects.

/** `[a, b]` */
export class AgInlineList extends InOrder<AgValue> {
  declare protected readonly inlineList: true;
}

/** `{a: 1, b: 2}` */
export class AgInlineObjects extends Named<AgInlinePair> {
  declare protected readonly inlineObjects: true;
}

/** Nested lines that start with `- `. */
export class AgNestedList extends InOrder<AgListObject> {
  declare protected readonly nestedList: true;
}

/** Nested lines that do not start with `- `. */
export class AgNestedObjects extends Named<AgObject> {
  declare protected readonly nestedObjects: true;
}

/** A file: the lines of its top, in the order they are written. */
export class AgDocument extends InOrder<AgRootObject> {
  /** The first object with the name. A list object is not looked at. */
  get(name: string): AgObject | undefined {
    for (const root of this) {
      if ("object" in root && root.object.name === name) return root.object;
    }
    return undefined;
  }

  /** Every object with the name, in the order they are written. */
  getAll(name: string): AgObject[] {
    const found: AgObject[] = [];
    for (const root of this) {
      if ("object" in root && root.object.name === name) found.push(root.object);
    }
    return found;
  }
}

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
  | "nested-mixed"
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
  const result: { document: WireNested[] } | { error: WireDiagnostic } = JSON.parse(
    bridge.parse(text),
  );
  if ("error" in result) throw new AgParseError(result.error);
  return new AgDocument(result.document.flatMap(rootObjectsFromWire));
}

/**
 * Writes the tree as it is: `{…}` stays `{…}`, nested lines stay nested.
 * Throws `AgWriteError`.
 */
export function stringify(document: AgDocument): string {
  const tree = [...document].map(rootObjectToWire);
  const result: { text: string } | { error: string } = JSON.parse(
    bridge.stringify(JSON.stringify(tree)),
  );
  if ("error" in result) throw new AgWriteError(result.error);
  return result.text;
}

// ---------------------------------------------------------------- the tree as JSON
// As ../moonbit/tree_json.mbt writes it. There the top of a file is an array
// of nested things: the lines of one kind that follow each other are one.

type WireNumber = { kind: "number"; value: string; double: boolean };

type WireValue =
  | { kind: "string"; value: string }
  | { kind: "boolean"; value: boolean }
  | WireNumber
  | { kind: "null" }
  | { kind: "inline list"; of: WireValue[] }
  | { kind: "inline objects"; of: WirePair[] };

type WirePair = { name: string; value: WireValue };

type WireNested =
  | { kind: "nested list"; of: WireListObject[] }
  | { kind: "nested objects"; of: WireObject[] };

type WireObject = { name: string; value: WireValue | WireNested; children: WireNested | null };

type WireListObject = WireObject | { value: WireValue; children: WireNested | null };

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
    case "inline list":
      return new AgInlineList(wire.of.map(valueFromWire));
    case "inline objects":
      return new AgInlineObjects(
        wire.of.map((pair) => ({ name: pair.name, value: valueFromWire(pair.value) })),
      );
  }
}

function nestedFromWire(wire: WireNested): AgNested {
  return wire.kind === "nested list"
    ? new AgNestedList(wire.of.map(listObjectFromWire))
    : new AgNestedObjects(wire.of.map(objectFromWire));
}

function rootObjectsFromWire(wire: WireNested): AgRootObject[] {
  return wire.kind === "nested list"
    ? wire.of.map((listObject) => ({ listObject: listObjectFromWire(listObject) }))
    : wire.of.map((object) => ({ object: objectFromWire(object) }));
}

function isWireNested(wire: WireValue | WireNested): wire is WireNested {
  return wire.kind === "nested list" || wire.kind === "nested objects";
}

function objectFromWire(wire: WireObject): AgObject {
  if (isWireNested(wire.value)) {
    return { name: wire.name, value: nestedFromWire(wire.value) };
  }
  const value = valueFromWire(wire.value);
  return wire.children === null
    ? { name: wire.name, value }
    : { name: wire.name, value, children: nestedFromWire(wire.children) };
}

function listObjectFromWire(wire: WireListObject): AgListObject {
  if ("name" in wire) return objectFromWire(wire);
  const value = valueFromWire(wire.value);
  return wire.children === null ? { value } : { value, children: nestedFromWire(wire.children) };
}

function isNested(value: unknown): value is AgNested {
  return value instanceof AgNestedList || value instanceof AgNestedObjects;
}

function valueToWire(value: AgValue): WireValue {
  if (value === null) return { kind: "null" };
  if (typeof value === "string") return { kind: "string", value };
  if (typeof value === "boolean") return { kind: "boolean", value };
  if (value instanceof AgNumber) {
    return { kind: "number", value: value.toString(), double: value.number !== undefined };
  }
  if (value instanceof AgInlineList) {
    return { kind: "inline list", of: [...value].map(valueToWire) };
  }
  if (value instanceof AgInlineObjects) {
    return {
      kind: "inline objects",
      of: [...value].map((pair) => ({ name: pair.name, value: valueToWire(pair.value) })),
    };
  }
  if (typeof value === "number") {
    throw new TypeError("a number of JavaScript is not a value: make one with AgNumber.fromNumber");
  }
  throw new TypeError("not a value");
}

function nestedToWire(nested: AgNested): WireNested {
  if (nested instanceof AgNestedList) {
    return { kind: "nested list", of: [...nested].map(listObjectToWire) };
  }
  if (nested instanceof AgNestedObjects) {
    return { kind: "nested objects", of: [...nested].map(objectToWire) };
  }
  throw new TypeError("not a nested list and not nested objects");
}

function rootObjectToWire(root: AgRootObject): WireNested {
  if ("object" in root) return { kind: "nested objects", of: [objectToWire(root.object)] };
  if ("listObject" in root) {
    return { kind: "nested list", of: [listObjectToWire(root.listObject)] };
  }
  throw new TypeError("not an object and not a list object");
}

function childrenToWire(children: AgNested | undefined): WireNested | null {
  return children === undefined ? null : nestedToWire(children);
}

function objectToWire(object: AgObject): WireObject {
  if (typeof object.name !== "string") throw new TypeError("the name of an object is not a string");
  const value = isNested(object.value) ? nestedToWire(object.value) : valueToWire(object.value);
  return { name: object.name, value, children: childrenToWire(object.children) };
}

function listObjectToWire(listObject: AgListObject): WireListObject {
  if ("name" in listObject) return objectToWire(listObject);
  return { value: valueToWire(listObject.value), children: childrenToWire(listObject.children) };
}
