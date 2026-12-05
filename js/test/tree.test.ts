// What is expected here is written by hand, from SPEC.md.
import assert from "node:assert/strict";
import { test } from "node:test";
import { AgNumber, AgParseError, AgWriteError, parse, stringify } from "../src/index.ts";
import type { AgDocument } from "../src/index.ts";

const one = AgNumber.parse("1")!;

test("a document is its objects, in order", () => {
  assert.deepEqual(parse("title: Argentum\nready: true\nowner!\n- a\n"), [
    { name: "title", value: "Argentum" },
    { name: "ready", value: true },
    { name: "owner", value: null },
    { value: "a" },
  ]);
});

test("a value in brackets and nested lines are the same tree", () => {
  const pos = [{ name: "pos", value: [{ name: "x", value: one }] }];
  assert.deepEqual(parse("pos: {x: 1}\n"), pos);
  assert.deepEqual(parse("pos:\n\tx: 1\n"), pos);

  const tags = [{ name: "tags", value: [{ value: "red" }, { name: "n", value: one }] }];
  assert.deepEqual(parse("tags: [red, n: 1]\n"), tags);
  assert.deepEqual(parse("tags:\n\t- red\n\t- n: 1\n"), tags);
});

test("the `- ` before a name changes nothing", () => {
  assert.deepEqual(parse("- a: 1\n"), parse("a: 1\n"));
});

test("the lines nested in a line that has a value are its children", () => {
  assert.deepEqual(parse("item: apple\n\tcount: 1\n\t- a\n"), [
    { name: "item", value: "apple", children: [{ name: "count", value: one }, { value: "a" }] },
  ]);
});

test("a number that a number of JavaScript holds", () => {
  const n = parse("n: 1e3\n")[0].value;
  assert.ok(n instanceof AgNumber);
  assert.equal(n.number, 1000);
  assert.equal(n.toNumber(), 1000);
  assert.equal(n.toString(), "1000");
});

test("a number that a number of JavaScript does not hold keeps its text", () => {
  const id = parse("id: 9007199254740993\n")[0].value;
  assert.ok(id instanceof AgNumber);
  assert.equal(id.number, undefined);
  assert.equal(id.toNumber(), 9007199254740992);
  assert.equal(id.toString(), "9007199254740993");
  assert.equal(BigInt(id.toString()), 9007199254740993n);

  const huge = parse("huge: 1e400\n")[0].value;
  assert.ok(huge instanceof AgNumber);
  assert.equal(huge.number, undefined);
  assert.equal(huge.toNumber(), Infinity);
});

test("a number is made from its text or from a number of JavaScript", () => {
  assert.equal(AgNumber.parse("1.5")?.number, 1.5);
  assert.equal(AgNumber.parse("9007199254740993")?.number, undefined);
  assert.equal(AgNumber.parse("0x10"), undefined);
  assert.equal(AgNumber.parse("abc"), undefined);
  assert.equal(AgNumber.fromNumber(42).toString(), "42");
  assert.equal(AgNumber.fromNumber(0.1).number, 0.1);
  assert.equal(AgNumber.fromNumber(Infinity).toString(), "inf");
  assert.equal(AgNumber.fromNumber(-Infinity).toString(), "-inf");
  assert.equal(AgNumber.fromNumber(NaN).toString(), "nan");
  assert.equal(AgNumber.parse("inf")?.number, Infinity);
  assert.equal(AgNumber.parse("-inf")?.number, -Infinity);
  assert.ok(Number.isNaN(AgNumber.parse("nan")?.number));
  assert.equal(AgNumber.parse("Infinity"), undefined);
});

test("a file that is not read throws an error that says where", () => {
  assert.throws(
    () => parse("title: x\nname value\n"),
    (error) => {
      assert.ok(error instanceof AgParseError);
      assert.ok(error instanceof Error);
      assert.equal(error.name, "AgParseError");
      assert.equal(error.code, "not-an-object");
      assert.equal(error.line, 2);
      assert.deepEqual(error.start, { line: 2, column: 1 });
      assert.ok(error.message.length > 0);
      assert.ok(error.render().includes("name value"));
      return true;
    },
  );
});

test("a document is written", () => {
  const document: AgDocument = [
    { name: "title", value: "Argentum" },
    { name: "owner", value: null },
    { name: "pos", value: [{ name: "x", value: one }] },
    { name: "tags", value: [{ value: "red" }, { value: true }] },
    { name: "item", value: "apple", children: [{ value: "a" }, { name: "b", value: "c" }] },
    { value: "last" },
  ];
  assert.equal(
    stringify(document),
    [
      "title: Argentum",
      "owner!",
      "pos: {x: 1}",
      "tags: [red, true]",
      "item: apple",
      "\t- a",
      "\tb: c",
      "- last",
      "",
    ].join("\n"),
  );
});

test("a string that would be read as something else is written in quotes", () => {
  const document: AgDocument = [{ name: "a", value: "true" }];
  assert.equal(stringify(document), 'a: "true"\n');
  assert.deepEqual(parse(stringify(document)), document);
});

test("a tree that no text reads back as is not written", () => {
  assert.throws(() => stringify([{ name: "a", value: "x", children: [] }]), AgWriteError);
});

test("what is not a value is not written", () => {
  // @ts-expect-error a number of JavaScript is not a value
  const withNumber: AgDocument = [{ name: "a", value: 1 }];
  assert.throws(() => stringify(withNumber), TypeError);
});