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
  readonly line: number;
  readonly column: number;
}

/** From `start` up to, but not including, `end`. */
export interface AgSpan {
  readonly start: AgPosition;
  readonly end: AgPosition;
}

/**
 * What is wrong with a file, and where. It is data and not an `Error`: show
 * it with `renderError`.
 */
export interface AgDiagnostic {
  /** The kind of error. */
  readonly code: AgErrorCode;
  /** What the error points at. */
  readonly span: AgSpan;
  /** What is wrong. */
  readonly message: string;
  /** How to write it instead. Not there when there is nothing to say. */
  readonly help?: string;
  /** The line the error is reported on, counted from 1: `span.start.line`. */
  readonly line: number;
}

/** Why a tree could not be written: no `.ag` text reads back as that tree. */
export interface AgWriteError {
  /** What is wrong. */
  readonly message: string;
}

/**
 * The error with the line it points at, to show to a person:
 *
 * ```text
 * error[not-an-object]: no value after `:`
 *  --> shop.ag:1:5
 *   |
 * 1 | a: {x: }
 *   |     ^^
 *   = help: inside brackets, a name without a value is written `name!`
 * ```
 *
 * `text` is the text that was read. `path` is put before the line number.
 *
 * Throws `TypeError` for what is not an error.
 */
export function renderError(
  error: AgDiagnostic,
  text: string,
  options?: { path?: string },
): string {
  if (typeof text !== "string") throw new TypeError("the text is not a string");
  const result = bridge.renderError(error, text, options?.path);
  if ("notError" in result) throw new TypeError(result.notError);
  return result.text;
}

// ---------------------------------------------------------------- reading and writing

/** What was made, or why it was not. */
export type AgResult<T, E> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: E };

/** Reads the text of a file. */
export function parse(text: string): AgResult<AgDocument, AgDiagnostic> {
  return bridge.parse(text);
}

/**
 * Writes a document. A value that is objects is written in brackets when the
 * line is short, and on nested lines otherwise.
 *
 * A tree that no text reads back as is an `AgWriteError`. Throws `TypeError`
 * for what is not a tree.
 */
export function stringify(document: AgDocument): AgResult<string, AgWriteError> {
  const result = bridge.stringify(document);
  if ("notTree" in result) throw new TypeError(result.notTree);
  return result;
}
