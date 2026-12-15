// What is expected here is written by hand, from SPEC.md.
import assert from "node:assert/strict";
import { test } from "node:test";
import { parse, renderError, stringify } from "../src/index.ts";
import type { AgDiagnostic, AgDocument, AgErrorCode } from "../src/index.ts";

/** The document, for a text that is read. */
function parsed(text: string): AgDocument {
  const result = parse(text);
  assert.ok(result.ok, result.ok ? "" : result.error.message);
  return result.value;
}

/** The text, for a document that is written. */
function written(document: AgDocument): string {
  const result = stringify(document);
  assert.ok(result.ok, result.ok ? "" : result.error.message);
  return result.value;
}

test("a document is its objects, in order", () => {
  assert.deepEqual(parsed("title: Argentum\nready: true\nowner!\n- a\n"), [
    { name: "title", value: "Argentum" },
    { name: "ready", value: true },
    { name: "owner", value: null },
    { value: "a" },
  ]);
});

test("a value in brackets and nested lines are the same tree", () => {
  const pos = [{ name: "pos", value: [{ name: "x", value: 1 }] }];
  assert.deepEqual(parsed("pos: {x: 1}\n"), pos);
  assert.deepEqual(parsed("pos:\n  x: 1\n"), pos);

  const tags = [{ name: "tags", value: [{ value: "red" }, { name: "n", value: 1 }] }];
  assert.deepEqual(parsed("tags: [red, n: 1]\n"), tags);
  assert.deepEqual(parsed("tags:\n  - red\n  n: 1\n"), tags);
});

test("`- ` before a name is an object without a name that holds it", () => {
  assert.deepEqual(parsed("steps:\n  - name: build\n    run: make\n"), [
    {
      name: "steps",
      value: [{ value: [{ name: "name", value: "build" }, { name: "run", value: "make" }] }],
    },
  ]);
  assert.deepEqual(parsed("- a: 1\n"), parsed("- {a: 1}\n"));
});

test("the lines nested in a line that has a value are its children", () => {
  assert.deepEqual(parsed("item: apple\n  count: 1\n  - a\n"), [
    { name: "item", value: "apple", children: [{ name: "count", value: 1 }, { value: "a" }] },
  ]);
});

test("a number is a number of JavaScript", () => {
  const object = parsed("n: 1e3\n")[0];
  assert.equal(object.exact, undefined);
  assert.deepEqual(object, { name: "n", value: 1000 });
  assert.deepEqual(
    parsed("a: inf\nb: -inf\n").map((one) => one.value),
    [Infinity, -Infinity],
  );
  assert.ok(Number.isNaN(parsed("a: nan\n")[0].value));
});

test("a number that a number of JavaScript does not hold is the nearest one, with what was written beside it", () => {
  assert.deepEqual(parsed("id: 9007199254740993\n"), [
    { name: "id", value: 9007199254740992, exact: "9007199254740993" },
  ]);
  assert.deepEqual(parsed("f: 0.1000000000000000000001\nhuge: 1e400\n"), [
    { name: "f", value: 0.1, exact: "0.1000000000000000000001" },
    { name: "huge", value: Infinity, exact: "1e400" },
  ]);
  assert.deepEqual(parsed("ids: [1, 9007199254740993]\n")[0].value, [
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
  const text = written(document);
  assert.ok(text.startsWith("a: 8080\nb: 0.1\nc: inf\nd: -inf\ne: nan\nf: -1.5\n"));
  assert.deepEqual(parsed(text), document);
});

test("what was written is written back, when the value is still the nearest number to it", () => {
  const text = "id: 9007199254740993\nf: 0.1000000000000000000001\nhuge: 1e400\n";
  assert.equal(written(parsed(text)), text);
  assert.equal(
    written([{ name: "id", value: 9007199254740992, exact: "9007199254740993" }]),
    "id: 9007199254740993\n",
  );
});

test("what was written is not looked at, when the value is another number or it is not the text of a number", () => {
  const [object] = parsed("id: 9007199254740993\n");
  object.value = 5;
  assert.equal(written([object]), "id: 5\n");

  assert.equal(written([{ name: "a", value: 1, exact: "abc" }]), "a: 1\n");
  assert.equal(written([{ name: "a", value: "x", exact: "1" }]), "a: x\n");
  assert.equal(written([{ name: "a", value: 1, exact: "1.0" }]), "a: 1\n");
});

test("a file that is read is a result with the document", () => {
  assert.deepEqual(parse("a: 1\n"), { ok: true, value: [{ name: "a", value: 1 }] });
});

test("a file that is not read is a result with an error that says where", () => {
  assert.deepEqual(parse("a: {x: }"), {
    ok: false,
    error: {
      code: "not-an-object",
      span: { start: { line: 1, column: 5 }, end: { line: 1, column: 7 } },
      message: "no value after `:`",
      help: "inside brackets, a name without a value is written `name!`",
      line: 1,
    },
  });
});

const shown = [
  "error[not-an-object]: no value after `:`",
  " --> shop.ag:1:5",
  "  |",
  "1 | a: {x: }",
  "  |     ^^",
  "  = help: inside brackets, a name without a value is written `name!`",
  "",
].join("\n");

test("an error is shown with the line it points at", () => {
  const text = "a: {x: }";
  const result = parse(text);
  assert.ok(!result.ok);
  assert.equal(renderError(result.error, text, { path: "shop.ag" }), shown);
  assert.equal(renderError(result.error, text), shown.replace("shop.ag:", ""));
  assert.equal(renderError(result.error, text, {}), shown.replace("shop.ag:", ""));
});

test("an error made by hand is shown", () => {
  const error: AgDiagnostic = {
    code: "not-an-object",
    span: { start: { line: 1, column: 5 }, end: { line: 1, column: 7 } },
    message: "no value after `:`",
    help: "inside brackets, a name without a value is written `name!`",
    line: 1,
  };
  assert.equal(renderError(error, "a: {x: }", { path: "shop.ag" }), shown);
});

test("an error of every code is shown", () => {
  const codes: AgErrorCode[] = [
    "after-bang",
    "bad-char",
    "empty-list-object",
    "indent-limit",
    "indent-unmatched",
    "inline-bracket",
    "inline-empty",
    "inline-junk",
    "inline-limit",
    "nested-after-bang",
    "nested-none",
    "no-space",
    "not-an-object",
    "quote-bare",
    "quote-escape",
    "quote-indent",
    "quote-unclosed",
  ];
  for (const code of codes) {
    const error: AgDiagnostic = {
      code,
      span: { start: { line: 1, column: 1 }, end: { line: 1, column: 2 } },
      message: "wrong",
      line: 1,
    };
    assert.equal(
      renderError(error, "a"),
      [`error[${code}]: wrong`, " --> 1:1", "  |", "1 | a", "  | ^", ""].join("\n"),
    );
  }
});

test("what is not an error is not shown", () => {
  const error = {
    code: "not-an-object",
    span: { start: { line: 1, column: 5 }, end: { line: 1, column: 7 } },
    message: "no value after `:`",
    line: 1,
  };
  const notErrors: unknown[] = [
    null,
    "error",
    [error],
    {},
    { ...error, code: "no-such-code" },
    { ...error, code: 1 },
    { ...error, message: undefined },
    { ...error, help: null },
    { ...error, span: undefined },
    { ...error, span: { start: { line: 1, column: 5 } } },
    { ...error, span: { start: { line: 0, column: 5 }, end: { line: 1, column: 7 } } },
    { ...error, span: { start: { line: 1.5, column: 5 }, end: { line: 1, column: 7 } } },
    { ...error, span: { start: { line: "1", column: 5 }, end: { line: 1, column: 7 } } },
  ];
  for (const notError of notErrors) {
    assert.throws(
      () => renderError(notError as AgDiagnostic, "a: {x: }"),
      TypeError,
      JSON.stringify(notError),
    );
  }
  assert.throws(() => renderError(error as AgDiagnostic, 1 as unknown as string), TypeError);
  assert.throws(
    () => renderError(error as AgDiagnostic, "a", { path: 1 as unknown as string }),
    TypeError,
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
    written(document),
    [
      "title: Argentum",
      "owner!",
      "pos: {x: 1}",
      "tags: [red, true]",
      "item: apple",
      "  - a",
      "  b: c",
      "- last",
      "",
    ].join("\n"),
  );
});

test("a string that would be read as something else is written in quotes", () => {
  const document: AgDocument = [{ name: "a", value: "true" }];
  assert.equal(written(document), 'a: "true"\n');
  assert.deepEqual(parsed(written(document)), document);
});

test("a tree that no text reads back as is not written", () => {
  const result = stringify([{ name: "a", value: "x", children: [] }]);
  assert.ok(!result.ok);
  assert.deepEqual(Object.keys(result.error), ["message"]);
  assert.ok(result.error.message.length > 0);
});

test("a document that is written is a result with the text", () => {
  assert.deepEqual(stringify([{ name: "a", value: 1 }]), { ok: true, value: "a: 1\n" });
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
