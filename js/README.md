# Argentum for TypeScript

The parser and the writer of [Argentum](../README.md), for JavaScript and
TypeScript. The reading and the writing are done by the MoonBit library in
`../src`, built for JavaScript.

It is not published yet.

```ts
import { parse, stringify, AgNumber, AgParseError } from "@starlivia/argentum";

const document = parse("title: Argentum\npos: {x: 1, y: 2}\ntag: red\ntag: blue\n");

document.get("title")?.value; // "Argentum"
document.getAll("tag").map((tag) => tag.value); // ["red", "blue"]

stringify(document); // the same text
```

## The tree

`parse` gives the file as a tree. It is not a plain object: a name may be
written more than once, and the order is kept.

| Written | Type | Has |
|---|---|---|
| a file | `AgDocument` | `nested`, `get`, `getAll` |
| `name: a`, `name:` | `AgObject` | `name`, `value`, `children` |
| `- a` | `AgValueObject` | `value`, `children` |
| `{a: 1}` | `AgInlineObjects` | `pairs` (`AgPair`: `name`, `value`), `get`, `getAll` |
| `[a, b]` | `AgInlineList` | `values` |
| nested lines without `- ` | `AgNestedObjects` | `objects`, `get`, `getAll` |
| nested lines with `- ` | `AgNestedList` | `listObjects` |

`get(name)` is the first one with the name, `getAll(name)` is every one, and
`for…of` gives them in the order they are written.

A string, a boolean and null are the values of JavaScript. A number is an
`AgNumber`:

```ts
const id = parse("id: 9007199254740993\n").get("id")?.value;
if (id instanceof AgNumber) {
  id.number; // undefined: a number of JavaScript does not hold it
  id.toNumber(); // 9007199254740992, the nearest one
  id.toString(); // "9007199254740993"
}
```

`stringify` writes a tree as it is: `{…}` stays `{…}`, and nested lines stay
nested. It takes a tree, not a plain object.

## Errors

`parse` throws an `AgParseError`, with `code`, `line`, `start`, `end`,
`message`, `help` and `render()`. `stringify` throws an `AgWriteError` for a
tree that no text reads back as.

## Working on it

```sh
pnpm install
pnpm test    # builds the MoonBit side, checks the types, runs the tests
pnpm build   # writes dist/
```

The tests read the cases in `../tests`, the same ones the MoonBit library
reads.
