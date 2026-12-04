# Argentum for TypeScript

The parser and the writer of [Argentum](../README.md), for JavaScript and
TypeScript. The reading and the writing are done by the MoonBit library in
`../src`, built for JavaScript.

It is not published yet.

```ts
import { parse, stringify, AgNumber, AgParseError } from "@starlivia/argentum";

const document = parse("title: Argentum\npos: {x: 1, y: 2}\n- red\n");
// [
//   { name: "title", value: "Argentum" },
//   { name: "pos", value: [{ name: "x", value: 1 }, { name: "y", value: 2 }] },
//   { value: "red" },
// ]

stringify(document); // the same text
```

## The tree

The types are the ones of the MoonBit library, with `Ag` in front.

```ts
type AgDocument = AgObject[];

interface AgObject {
  name?: string; // not there for `- value`
  value: AgValue;
  children?: AgObject[];
}

type AgValue = string | boolean | AgNumber | null | AgObject[];
```

- A document is its objects, in the order they are written. A name may be
  written more than once.
- How a value is written is not in the tree: `pos: {x: 1}` and a `pos:` with
  `x: 1` nested in it are the same, and so are `- name: a` and `name: a`.
- The lines nested in `name: value` are its `children`. The lines nested in
  `name:` are its `value`.

A string, a boolean and null are the values of JavaScript. A number is an
`AgNumber`:

```ts
const id = parse("id: 9007199254740993\n")[0].value;
if (id instanceof AgNumber) {
  id.number; // undefined: a number of JavaScript does not hold it
  id.toNumber(); // 9007199254740992, the nearest one
  id.toString(); // "9007199254740993"
}
```

`stringify` writes a value that is objects in brackets when the line is at
most 80 long, and on nested lines otherwise.

There is nothing yet to look an object up by its name.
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
