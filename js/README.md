# Argentum for TypeScript

The parser and the writer of
[Argentum](https://github.com/Project-Starlivia/argentum#readme), for
JavaScript and TypeScript. The reading and the writing are done by the
[MoonBit library](https://github.com/Project-Starlivia/argentum/tree/main/src),
built for JavaScript.

It is an alpha, and it is not on npm yet. A release on GitHub has the package
as a file:

```sh
npm install https://github.com/Project-Starlivia/argentum/releases/download/js-v0.1.0-alpha.0/starlivia-argentum-0.1.0-alpha.0.tgz
```

```ts
import { parse, stringify, renderError } from "@starlivia/argentum";

const text = "title: Argentum\npos: {x: 1, y: 2}\n- red\n";
const read = parse(text);
if (read.ok) {
  read.value;
  // [
  //   { name: "title", value: "Argentum" },
  //   { name: "pos", value: [{ name: "x", value: 1 }, { name: "y", value: 2 }] },
  //   { value: "red" },
  // ]

  stringify(read.value); // { ok: true, value: the same text }
} else {
  console.error(renderError(read.error, text, { path: "shop.ag" }));
}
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
// {
//   ok: true,
//   value: [
//     { name: "port", value: 8080 },
//     { name: "id", value: 9007199254740992, exact: "9007199254740993" },
//   ],
// }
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

`parse` and `stringify` do not throw for a text that is not read or a tree
that no text reads back as. They give a result:

```ts
type AgResult<T, E> = { ok: true; value: T } | { ok: false; error: E };

function parse(text: string): AgResult<AgDocument, AgDiagnostic>;
function stringify(document: AgDocument): AgResult<string, AgWriteError>;
```

An error is data, and not an `Error`:

```ts
interface AgDiagnostic {
  code: AgErrorCode; // "not-an-object", and the other codes of SPEC.md
  span: AgSpan; // { start: { line, column }, end: { line, column } }, from 1
  message: string;
  help?: string;
  line: number; // span.start.line
}

interface AgWriteError {
  message: string;
}
```

`parse` stops at the first error. `renderError` shows it with the line it
points at. It takes the text that was read, and the path of the file if there
is one:

```ts
const text = "a: {x: }";
const read = parse(text);
if (!read.ok) console.error(renderError(read.error, text, { path: "shop.ag" }));
// error[not-an-object]: no value after `:`
//  --> shop.ag:1:5
//   |
// 1 | a: {x: }
//   |     ^^
//   = help: inside brackets, a name without a value is written `name!`
```

`stringify` and `renderError` throw a `TypeError` for what is not a tree and
what is not an error. With the types kept, that does not happen.

## Working on it

```sh
pnpm install
pnpm test    # builds the MoonBit side, checks the types, runs the tests
pnpm build   # writes dist/
pnpm tarball # tests, builds, and writes the file a release has
```

The tests read the cases in `../tests`, the same ones the MoonBit library
reads.
