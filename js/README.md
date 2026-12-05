# Argentum for TypeScript

The parser and the writer of [Argentum](../README.md), for JavaScript and
TypeScript. The reading and the writing are done by the MoonBit library in
`../src`, built for JavaScript.

It is not published yet.

```ts
import { parse, stringify, AgParseError } from "@starlivia/argentum";

const document = parse("title: Argentum\npos: {x: 1, y: 2}\n- red\n");
// [
//   { name: "title", value: "Argentum" },
//   { name: "pos", value: [{ name: "x", value: 1 }, { name: "y", value: 2 }] },
//   { value: "red" },
// ]

stringify(document); // the same text
```

## The tree

The types are the ones of the MoonBit library, with `Ag` in front, but for a
number.

```ts
type AgDocument = AgObject[];

interface AgObject {
  name?: string; // not there for `- value`
  value: AgValue;
  exact?: string; // what was written, for a number that `value` does not hold
  children?: AgObject[];
}

type AgValue = string | boolean | number | null | AgObject[];
```

- A document is its objects, in the order they are written. A name may be
  written more than once.
- How a value is written is not in the tree: `pos: {x: 1}` and a `pos:` with
  `x: 1` nested in it are the same, and so are `- name: a` and `name: a`.
- The lines nested in `name: value` are its `children`. The lines nested in
  `name:` are its `value`.

A string, a boolean, a number and null are the values of JavaScript. `inf` is
`Infinity`, and `nan` is `NaN`.

A number that a `number` of JavaScript does not hold is the nearest one, and
the object has what was written in `exact`:

```ts
parse("port: 8080\nid: 9007199254740993\n");
// [
//   { name: "port", value: 8080 },
//   { name: "id", value: 9007199254740992, exact: "9007199254740993" },
// ]
```

`stringify` writes `exact` when `value` is still the nearest `number` to it,
so a file that is read and written keeps its numbers. After `object.value = 5`
it writes `5`: an `exact` that is left there is not looked at.

This is the one place where the tree is not the MoonBit one, which holds such
a number as its text only.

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
