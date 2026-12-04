// What is expected here is written by hand, from SPEC.md.
import assert from "node:assert/strict";
import { test } from "node:test";
import {
  AgDocument,
  AgInlineList,
  AgInlineObjects,
  AgNestedList,
  AgNestedObjects,
  AgNumber,
  AgParseError,
  AgWriteError,
  parse,
  stringify,
} from "../src/index.ts";

test("an object is read by its name", () => {
  const document = parse("title: Argentum\nready: true\nowner!\n");
  assert.equal(document.get("title")?.value, "Argentum");
  assert.equal(document.get("ready")?.value, true);
  assert.equal(document.get("owner")?.value, null);
  assert.equal(document.get("missing"), undefined);
});

test("get is the first object with the name, getAll is every one", () => {
  const document = parse("tag: red\nsize: 3\ntag: blue\n");
  assert.equal(document.get("tag")?.value, "red");
  assert.deepEqual(
    document.getAll("tag").map((object) => object.value),
    ["red", "blue"],
  );
  assert.deepEqual(document.getAll("missing"), []);
});

test("a document gives its objects in the order they are written", () => {
  const document = parse("b: 1\na: 2\n");
  assert.deepEqual(
    [...document].map((object) => ("name" in object ? object.name : undefined)),
    ["b", "a"],
  );
});

test("inline objects and nested objects are read the same way", () => {
  const inline = parse("pos: {x: 1, y: 2}\n").get("pos")?.value;
  const nested = parse("pos:\n\tx: 1\n\ty: 2\n").get("pos")?.value;
  assert.ok(inline instanceof AgInlineObjects);
  assert.ok(nested instanceof AgNestedObjects);
  for (const objects of [inline, nested]) {
    const y = objects.get("y")?.value;
    assert.ok(y instanceof AgNumber);
    assert.equal(y.number, 2);
    assert.deepEqual(
      [...objects].map((one) => one.name),
      ["x", "y"],
    );
  }
});

test("an inline list and a nested list", () => {
  const inline = parse("tags: [red, blue]\n").get("tags")?.value;
  assert.ok(inline instanceof AgInlineList);
  assert.deepEqual([...inline], ["red", "blue"]);

  const nested = parse("tags:\n\t- red\n\t- name: blue\n").get("tags")?.value;
  assert.ok(nested instanceof AgNestedList);
  assert.deepEqual([...nested], [{ value: "red" }, { name: "name", value: "blue" }]);
});

test("the lines nested in a line that has a value are its children", () => {
  const item = parse("item: apple\n\tcount: 3\n").get("item");
  assert.equal(item?.value, "apple");
  assert.ok(item?.children instanceof AgNestedObjects);
  assert.equal(String(item.children.get("count")?.value), "3");

  assert.equal(parse("item: apple\n").get("item")?.children, undefined);
  assert.equal(parse("item:\n\tcount: 3\n").get("item")?.children, undefined);
});

test("the top of a file may have objects and list objects", () => {
  const document = parse("title: x\n- a\n- b: 1\nlast: y\n");
  assert.equal(document.nested.length, 3);
  assert.ok(document.nested[0] instanceof AgNestedObjects);
  assert.ok(document.nested[1] instanceof AgNestedList);
  assert.ok(document.nested[2] instanceof AgNestedObjects);
  assert.equal([...document].length, 4);
  // A list object is not looked at by its name.
  assert.equal(document.get("b"), undefined);
  assert.equal(document.get("last")?.value, "y");
});

test("a number that a number of JavaScript holds", () => {
  const n = parse("n: 1e3\n").get("n")?.value;
  assert.ok(n instanceof AgNumber);
  assert.equal(n.number, 1000);
  assert.equal(n.toNumber(), 1000);
  assert.equal(n.toString(), "1000");
});

test("a number that a number of JavaScript does not hold keeps its text", () => {
  const id = parse("id: 9007199254740993\n").get("id")?.value;
  assert.ok(id instanceof AgNumber);
  assert.equal(id.number, undefined);
  assert.equal(id.toNumber(), 9007199254740992);
  assert.equal(id.toString(), "9007199254740993");
  assert.equal(BigInt(id.toString()), 9007199254740993n);

  const huge = parse("huge: 1e400\n").get("huge")?.value;
  assert.ok(huge instanceof AgNumber);
  assert.equal(huge.number, undefined);
  assert.equal(huge.toNumber(), Infinity);
});

test("a number is made from its text or from a number of JavaScript", () => {
  assert.equal(AgNumber.parse("1.5")?.number, 1.5);
  assert.equal(AgNumber.parse("9007199254740993")?.number, undefined);
  assert.equal(AgNumber.parse("0x10"), undefined);
  assert.equal(AgNumber.parse("abc"), undefined);
  assert.equal(AgNumber.fromNumber(42)?.toString(), "42");
  assert.equal(AgNumber.fromNumber(0.1)?.number, 0.1);
  assert.equal(AgNumber.fromNumber(NaN), undefined);
  assert.equal(AgNumber.fromNumber(Infinity), undefined);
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

test("a tree is written as it is", () => {
  const document = new AgDocument([
    new AgNestedObjects([
      { name: "title", value: "Argentum" },
      { name: "owner", value: null },
      { name: "pos", value: new AgInlineObjects([{ name: "x", value: AgNumber.fromNumber(1)! }]) },
      { name: "size", value: new AgNestedObjects([{ name: "w", value: AgNumber.parse("2")! }]) },
      { name: "tags", value: new AgInlineList(["red", true]) },
      {
        name: "item",
        value: "apple",
        children: new AgNestedList([{ value: "a" }, { name: "b", value: "c" }]),
      },
    ]),
    new AgNestedList([{ value: "last" }]),
  ]);
  assert.equal(
    stringify(document),
    [
      "title: Argentum",
      "owner!",
      "pos: {x: 1}",
      "size:",
      "\tw: 2",
      "tags: [red, true]",
      "item: apple",
      "\t- a",
      "\t- b: c",
      // A blank line is put where list objects and objects meet at the top.
      "",
      "- last",
      "",
    ].join("\n"),
  );
});

test("a string that would be read as something else is written in quotes", () => {
  const document = new AgDocument([new AgNestedObjects([{ name: "a", value: "true" }])]);
  assert.equal(stringify(document), 'a: "true"\n');
  assert.equal(parse(stringify(document)).get("a")?.value, "true");
});

test("a tree that no text reads back as is not written", () => {
  const empty = new AgDocument([new AgNestedObjects([{ name: "a", value: new AgNestedObjects() }])]);
  assert.throws(() => stringify(empty), AgWriteError);
});

test("what is not a value is not written", () => {
  const withNumber = new AgDocument([
    // @ts-expect-error a number of JavaScript is not a value
    new AgNestedObjects([{ name: "a", value: 1 }]),
  ]);
  assert.throws(() => stringify(withNumber), TypeError);

  const withBoth = new AgDocument([
    new AgNestedObjects([
      // @ts-expect-error nested lines are the value, so there are no children
      { name: "a", value: new AgNestedObjects([{ name: "b", value: "c" }]), children: new AgNestedList([{ value: "d" }]) },
    ]),
  ]);
  assert.throws(() => stringify(withBoth), AgWriteError);
});
