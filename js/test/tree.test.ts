// What is expected here is written by hand, from SPEC.md.
import assert from "node:assert/strict";
import { test } from "node:test";
import { AgParseError, AgWriteError, parse, stringify } from "../src/index.ts";
import type { AgDocument } from "../src/index.ts";

test("a document is its objects, in order", () => {
  assert.deepEqual(parse("title: Argentum\nready: true\nowner!\n- a\n"), [
    { name: "title", value: "Argentum" },
    { name: "ready", value: true },
    { name: "owner", value: null },
    { value: "a" },
  ]);
});

test("a value in brackets and nested lines are the same tree", () => {
  const pos = [{ name: "pos", value: [{ name: "x", value: 1 }] }];
  assert.deepEqual(parse("pos: {x: 1}\n"), pos);
  assert.deepEqual(parse("pos:\n\tx: 1\n"), pos);

  const tags = [{ name: "tags", value: [{ value: "red" }, { name: "n", value: 1 }] }];
  assert.deepEqual(parse("tags: [red, n: 1]\n"), tags);
  assert.deepEqual(parse("tags:\n\t- red\n\t- n: 1\n"), tags);
});

test("the `- ` before a name changes nothing", () => {
  assert.deepEqual(parse("- a: 1\n"), parse("a: 1\n"));
});

test("the lines nested in a line that has a value are its children", () => {
  assert.deepEqual(parse("item: apple\n\tcount: 1\n\t- a\n"), [
    { name: "item", value: "apple", children: [{ name: "count", value: 1 }, { value: "a" }] },
  ]);
});

test("a number is a number of JavaScript", () => {
  const object = parse("n: 1e3\n")[0];
  assert.equal(object.exact, undefined);
  assert.deepEqual(object, { name: "n", value: 1000 });
  assert.deepEqual(
    parse("a: inf\nb: -inf\n").map((one) => one.value),
    [Infinity, -Infinity],
  );
  assert.ok(Number.isNaN(parse("a: nan\n")[0].value));
});

test("a number that a number of JavaScript does not hold is the nearest one, with what was written beside it", () => {
  assert.deepEqual(parse("id: 9007199254740993\n"), [
    { name: "id", value: 9007199254740992, exact: "9007199254740993" },
  ]);
  assert.deepEqual(parse("f: 0.1000000000000000000001\nhuge: 1e400\n"), [
    { name: "f", value: 0.1, exact: "0.1000000000000000000001" },
    { name: "huge", value: Infinity, exact: "1e400" },
  ]);
  assert.deepEqual(parse("ids: [1, 9007199254740993]\n")[0].value, [
    { value: 1 },
    { value: 9007199254740992, exact: "9007199254740993" },
  ]);
});

test("a number is written", () => {
  const document: AgDocument = [
    { name: "a", value: 8080 },
    { name: "b", value: 0.1 },
    { name: "c", value: Infinity },
    { name: "d", value: -Infinity },
    { name: "e", value: NaN },
    { name: "f", value: -1.5 },
    { name: "g", value: 1e21 },
    { name: "h", value: 1e-7 },
    { name: "i", value: 5e-324 },
    { name: "j", value: 1.7976931348623157e308 },
  ];
  const text = stringify(document);
  assert.ok(text.startsWith("a: 8080\nb: 0.1\nc: inf\nd: -inf\ne: nan\nf: -1.5\n"));
  assert.deepEqual(parse(text), document);
});

test("what was written is written back, when the value is still the nearest number to it", () => {
  const text = "id: 9007199254740993\nf: 0.1000000000000000000001\nhuge: 1e400\n";
  assert.equal(stringify(parse(text)), text);
  assert.equal(
    stringify([{ name: "id", value: 9007199254740992, exact: "9007199254740993" }]),
    "id: 9007199254740993\n",
  );
});

test("what was written is not looked at, when the value is another number or it is not the text of a number", () => {
  const [object] = parse("id: 9007199254740993\n");
  object.value = 5;
  assert.equal(stringify([object]), "id: 5\n");

  assert.equal(stringify([{ name: "a", value: 1, exact: "abc" }]), "a: 1\n");
  assert.equal(stringify([{ name: "a", value: "x", exact: "1" }]), "a: x\n");
  assert.equal(stringify([{ name: "a", value: 1, exact: "1.0" }]), "a: 1\n");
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
    { name: "pos", value: [{ name: "x", value: 1 }] },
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
  // @ts-expect-error a bigint is not a value
  const withBigint: AgDocument = [{ name: "a", value: 1n }];
  assert.throws(() => stringify(withBigint), TypeError);

  const notTrees: unknown[] = [
    "a: 1",
    [["a", 1]],
    [null],
    [{ name: "a" }],
    [{ name: 1, value: "x" }],
    [{ name: "a", value: "x", children: null }],
    [{ name: "a", value: { x: 1 } }],
  ];
  for (const notTree of notTrees) {
    assert.throws(() => stringify(notTree as AgDocument), TypeError, JSON.stringify(notTree));
  }
});
