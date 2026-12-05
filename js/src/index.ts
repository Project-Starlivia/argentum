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
  constructor(wire: bridge.Diagnostic) {
    super(wire.message);
    this.name = "AgParseError";
    this.code = wire.code;
    this.help = wire.help;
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
  const result = bridge.parse(text);
  if ("error" in result) throw new AgParseError(result.error);
  return result.document;
}

/**
 * Writes a document. A value that is objects is written in brackets when the
 * line is short, and on nested lines otherwise.
 *
 * Throws `AgWriteError` for a tree that no text reads back as, and
 * `TypeError` for what is not a tree.
 */
export function stringify(document: AgDocument): string {
  const result = bridge.stringify(document);
  if ("notTree" in result) throw new TypeError(result.notTree);
  if ("error" in result) throw new AgWriteError(result.error);
  return result.text;
}
