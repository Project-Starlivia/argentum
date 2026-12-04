// The cases in ../../tests, which every implementation of Argentum reads the
// same way. ../../src/cases_test.mbt says what the .json files are.
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import {
  AgInlineList,
  AgInlineObjects,
  AgNestedList,
  AgNumber,
  AgParseError,
  parse,
  stringify,
} from "../src/index.ts";
import type { AgDocument, AgListObject, AgNested, AgValue } from "../src/index.ts";

type Run = { list: unknown[] } | { objects: unknown[] };

const cases = join(import.meta.dirname, "../../tests");

function names(dir: string): string[] {
  return readdirSync(join(cases, dir)).sort();
}

/** A file as text. A BOM is left in for the parser to ignore. */
function read(...path: string[]): string {
  return readFileSync(join(cases, ...path), "utf8");
}

/** The lines of one kind that follow each other at the top are one run. */
function documentJson(document: AgDocument): unknown {
  const runs: Run[] = [];
  for (const root of document) {
    const last = runs.at(-1);
    if ("object" in root) {
      if (last !== undefined && "objects" in last) last.objects.push(objectJson(root.object));
      else runs.push({ objects: [objectJson(root.object)] });
    } else {
      if (last !== undefined && "list" in last) last.list.push(objectJson(root.listObject));
      else runs.push({ list: [objectJson(root.listObject)] });
    }
  }
  return runs;
}

function nestedJson(nested: AgNested): unknown {
  return nested instanceof AgNestedList
    ? { list: [...nested].map(objectJson) }
    : { objects: [...nested].map(objectJson) };
}

function objectJson(object: AgListObject): unknown {
  const json: Record<string, unknown> = {};
  if ("name" in object) json.name = object.name;
  json.value =
    object.value instanceof AgNestedList || !isValue(object.value)
      ? nestedJson(object.value as AgNested)
      : valueJson(object.value);
  if (object.children !== undefined) json.children = nestedJson(object.children);
  return json;
}

function isValue(value: AgValue | AgNested): value is AgValue {
  return (
    value === null ||
    typeof value !== "object" ||
    value instanceof AgNumber ||
    value instanceof AgInlineList ||
    value instanceof AgInlineObjects
  );
}

function valueJson(value: AgValue): unknown {
  if (value instanceof AgNumber) return value.number ?? { number: value.toString() };
  if (value instanceof AgInlineList) {
    return { list: [...value].map((one) => ({ value: valueJson(one) })) };
  }
  if (value instanceof AgInlineObjects) {
    return {
      objects: [...value].map((pair) => ({ name: pair.name, value: valueJson(pair.value) })),
    };
  }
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
