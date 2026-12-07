# tree-sitter-argentum

A [tree-sitter](https://tree-sitter.github.io/) grammar for Argentum (`.ag`), written from [SPEC.md](../SPEC.md).
Editors use it to color a file, to list its objects, and to match its brackets. It does not replace the parser in [`src/`](../src):
it reads a file that has errors as far as it can, and it does not see every error.

## The tree

The nodes are named with the words of the SPEC.

| Node | What it is |
|---|---|
| `document` | the objects and list objects at the top level |
| `object` | an object: `name: value`, `name:`, or `name!`, on a line or inside brackets, or a value without a name after `- ` or on a line inside `[` over lines |
| `list_object` | `- ` and the `object` without a name that it writes |
| `block` | objects that follow each other at one column, `object`s and `list_object`s: the lines nested in a line, and what `- ` opens before an object or another `- ` |
| `name` | a name, plain or quoted (it then has a `quoted` in it) |
| `string`, `number`, `boolean`, `null` | a plain value, by what it is read as |
| `quoted` | a quoted value or name, with an `escape` for each escape |
| `multi_line_quoted` | a multi-line quoted value, with a `value_line` for each line that is not blank |
| `inline_list` | `[…]`, with an `object` for each `name: value` or `name!`, and a value for anything else |
| `inline_objects` | `{…}`, with an `object` for each `name: value` or `name!` |
| `bracket_list` | `[`, the lines in it (an `object` each, with a name or without one), and the line with `]` |
| `bracket_objects` | `{`, the lines in it (an `object` each), and the line with `}` |
| `comment` | a comment |

An `object` has the fields `name`, `value` and `children`. One without a name has no `name`, and one inside brackets has no `children`.
In the SPEC, each object in `[…]`, on one line or over lines, is a list object too. The tree has a `list_object` only where a `- ` is written.
The lines nested in `name:` are its `value`. Those of `name: value` are its `children`.

```
item: apple
  count: 3
```

```
(document
  (object
    name: (name)
    value: (string)
    children: (block
      (object
        name: (name)
        value: (number)))))
```

After `- `, an object or another `- ` opens a block where it is written. That block is the `value` of the `object` of the `list_object`:
the object on the line, and the lines at its column.

```
- name: build
  run: make
```

```
(document
  (list_object
    (object
      value: (block
        (object
          name: (name)
          value: (string))
        (object
          name: (name)
          value: (string))))))
```

A comment before a line that opens or closes a block is outside the blocks that line closes, and inside the one it opens.

## What the scanner does

`src/scanner.c` is written by hand. It tells what depends on a whole line, or on the lines before it:

- the column of a line, where a space is one column and a tab goes to the next multiple of 2, and with it the blocks the line opens and closes;
- what a line is: a comment, a list object, or an object;
- where a plain name ends: at the first `:` that whitespace or the end of the line follows, or at a `!` at the end;
- after `- `, whether an object or another `- ` follows, and the column of the block it opens;
- inside `[…]`, whether an object or a value follows;
- how a value on a line is written, by its first and its last character together, and what a plain one is read as;
- the lines of a multi-line quoted value, the line that closes it, at any column, and that each value line starts with the whitespace of that line;
- which lines are in brackets over lines, what each line in `[` is, and the line that closes the brackets, at any column. The blocks outside the brackets are not seen inside them.

It also reads the plain names and values inside brackets, and the escapes inside quotes, so that each is read once.

## How fast it is

The time goes to tree-sitter itself, for each token and each node, more than to the scanner. So the grammar makes few of them:

- a plain name is one token, and that token is the `name` node;
- the end of a line is no token: the next token is that of the line that follows;
- the text inside quotes is in no token. A `quoted` has its two `"` and its `escape`s, and a `value_line` without an escape is one token;
- the rules that only group others are written `inline`, and make no node.

`npm run bench` reads texts like those of [`benches/`](../benches) and prints the time for each. With the folder of a grammar for YAML, it reads the same data in YAML with that grammar too.

## What the grammar does not see

These are errors in the SPEC, and the grammar reads them without an error:

- a character that cannot be written directly (`bad-char`), except a CR without LF;
- inline lists and inline objects nested more than 128 deep (`inline-limit`).

Every other invalid case in [`tests/`](../tests) gives an `ERROR` or a `MISSING` node. Where it is, and how much of the file around it is still read, is up to tree-sitter.

## Working on it

```
npm install
npx tree-sitter generate   # after a change to grammar.js; commit src/
npx tree-sitter test       # test/corpus (trees) and test/highlight (colors)
npm run cases              # the cases in ../tests
npm run bench              # how long the grammar takes
```

`src/parser.c` is generated, and it is committed: Zed builds the grammar from the repository and does not run `tree-sitter generate`.

`npm run cases` runs the grammar over every case in [`tests/`](../tests): no error in a valid case, and an error in an invalid one.
The invalid cases the grammar does not see are listed in `test/cases.mjs`.
