// The cases in ../../tests, which every implementation of Argentum reads the
// same way. ../../src/cases_test.mbt says what the .json files are.
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import { AgParseError, parse, stringify } from "../src/index.ts";
import type { AgDocument, AgObject } from "../src/index.ts";

const cases = join(import.meta.dirname, "../../tests");

function names(dir: string): string[] {
  return readdirSync(join(cases, dir)).sort();
}

/** A file as text. A BOM is left in for the parser to ignore. */
function read(...path: string[]): string {
  return readFileSync(join(cases, ...path), "utf8");
}

function documentJson(document: AgDocument): unknown {
  return document.map(objectJson);
}

function objectJson(object: AgObject): unknown {
  const json: Record<string, unknown> = {};
  if (object.name !== undefined) json.name = object.name;
  json.value = valueJson(object);
  if (object.children !== undefined) json.children = documentJson(object.children);
  return json;
}

function valueJson(object: AgObject): unknown {
  const value = object.value;
  if (typeof value === "number") {
    // JSON holds neither an infinity nor NaN, nor a number that was rounded.
    if (object.exact !== undefined) return { number: object.exact };
    if (Number.isNaN(value)) return { number: "nan" };
    if (!Number.isFinite(value)) return { number: value > 0 ? "inf" : "-inf" };
    return value;
  }
  if (Array.isArray(value)) return documentJson(value);
  return value;
}

test("cases: tests/valid is read as the expected tree", () => {
  assert.ok(names("valid").length > 0);
  for (const name of names("valid")) {
    const expected = JSON.parse(read("valid", name, "expected.json"));
    const actual = documentJson(parse(read("valid", name, "input.ag")));
    assert.deepEqual(actual, expected, `valid/${name}`);
  }
});

test("cases: tests/invalid is an error on the expected line, with the expected code", () => {
  assert.ok(names("invalid").length > 0);
  for (const name of names("invalid")) {
    const expected = JSON.parse(read("invalid", name, "expected.json"));
    assert.throws(
      () => parse(read("invalid", name, "input.ag")),
      (error) => {
        assert.ok(error instanceof AgParseError, `invalid/${name}`);
        assert.deepEqual({ line: error.line, code: error.code }, expected, `invalid/${name}`);
        return true;
      },
    );
  }
});

test("cases: tests/valid, written and read again, is the same tree", () => {
  for (const name of names("valid")) {
    const first = parse(read("valid", name, "input.ag"));
    const second = parse(stringify(first));
    assert.deepEqual(documentJson(second), documentJson(first), `valid/${name}`);
  }
});