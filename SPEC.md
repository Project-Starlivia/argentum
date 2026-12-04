# Argentum Specification

A supplement to the [README](README.md). What the README already says is not repeated here.

## Principles

- **One kind of node.** Every node has a name, a value, and children.
- **Few types, read narrowly.** A value is a string unless it is exactly `true`, `false`, `null`, or a number.
- **What you see is the value.** Invisible things (trailing whitespace, the kind of line break) carry no meaning.
  To put something invisible in a value, quote it and write it in a visible form.
- **Meaning belongs to the application.** Which names are allowed and what a value means is decided outside Argentum.
- **Invalid input is always an error.** A parser never guesses.

## File

- A `.ag` file is UTF-8. Bytes that are not UTF-8 are rejected, never replaced with other characters.
- Turning bytes into characters is outside Argentum. Everything below is about characters.
- A leading U+FEFF (BOM) is ignored.
- Line breaks are LF or CRLF. A line break inside a value is always LF. The final line break is optional.
- "Whitespace" means space and tab. Trailing whitespace is ignored on every line.
- Control characters other than tab and line breaks, and a CR without LF, cannot be written directly.
  Write them as `\u{…}` inside quotes.
- An empty file, or a file with only comments, is valid. It has zero nodes.

## Classifying lines

Lines are classified top to bottom, in this order. The "previous node" is the last node before the line (list items included).

1. A multi-line quoted value is open: a value line, or the line that closes it.
2. Empty or whitespace only: a blank line.
3. `#` follows the tabs: a comment.
4. Anything else: a node.

Blank lines are skipped. A comment may have any number of tabs.

## Nodes

| Form | Value | Children |
|---|---|---|
| `name: value` | what is written on the line | optional |
| `name:` | the lines below it; there must be some | none |
| `name!` | null | none |

- A node may have at most one more tab than the previous node. The first line has zero.
- A node has at most 128 tabs. The lines of a multi-line value are not counted.
- `:` is followed by whitespace (a space or a tab) or the end of the line.
  All the whitespace after it is left out of the value: `name:    value`.
- If nothing is left after removing whitespace, the line is the same as `name:`.
- The lines one tab deeper than a node belong to it. Below `name: value` they are its children,
  and below `name:` they are its value. Either every one of them is a list item (a line that starts with `- `), or none is.
- At the top level (zero tabs) the two kinds can alternate. Each run of list items is a list,
  and each run of other lines is a sequence of named nodes. Blank lines and comments do not split a run.

## Names

- A plain name is one or more characters with no whitespace among them. Symbols are ordinary characters:
  `title`, `Title`, `2024`, `名前`, `runs-on`, `depends_on`, `$ref`, `a.b`, `-x`.
- A plain name does not start with `"`, `[`, or `{`.
  A line that starts with `#` is a comment, and a line that starts with `- ` is a list item, before any name is read.
- A plain name ends at the first `:` that is followed by whitespace or the end of the line.
  A `:` followed by anything else is part of the name: `a:b: 1` has the name `a:b`.
- When the line has no such `:` and ends with `!`, the name is everything before that `!`: `a!b!` has the name `a!b`.
- Whitespace between a name and its `:` or `!` is ignored: `name  : value` has the name `name`, and `closed !` the name `closed`.
- Any other name is quoted: `"a b": 1`, `"#a": 1`, `"[x]"!`. It is written like a quoted value, with the same escapes,
  and only whitespace may come between the closing `"` and the `:` or `!`.
  The name is the text inside the quotes. It may be empty: `"": 1`.
- A name is always a string. The name of `1: a` is the string `1`, and that of `true: a` is the string `true`.
- No symbol is set aside for later use.

## Reading a value

| Value | Read as |
|---|---|
| Starts with `"` and ends with `"` | quoted |
| Starts with `[` and ends with `]` | value list |
| Starts with `{` and ends with `}` | inline nodes |
| Only `"` | multi-line quoted; the lines that follow belong to it |
| Anything else | plain |

A value that merely starts with `"`, `[`, or `{` is plain. No symbol is special at the start of a value.
A value list and inline nodes are values like any other: the node can have children below it.

```
link: [text](https://example.com)
say: "yes" he said
note: **important**
glob: *.txt
```

To write a string whose whole shape is `"…"`, `[…]`, or `{…}`, quote it (`"[todo]"`, `"{{ name }}"`).

## Types

A quoted value is always a string. A plain value is read by its whole text:

| Plain value | Read as |
|---|---|
| `true`, `false` | a boolean |
| `null` | null |
| a number | a number |
| anything else | a string |

- A number has the form of a JSON number: an optional `-`, then `0` or digits that do not start with `0`,
  then an optional fraction (`.` and digits), then an optional exponent (`e` or `E`, an optional sign, and digits).
  `0`, `-1`, `1.5`, `1e3`, `-0.5E-2`.
- Nothing else is a number, a boolean, or null. These are strings:
  `True`, `yes`, `NO`, `~`, `010`, `+1`, `.5`, `1.`, `0x10`, `1_000`, `12:30`, `2026-12-02`, `1.2.3`, `NaN`.
- To write one of them as a string, quote it: `"true"`, `"null"`, `"1"`.
- Argentum says which values are numbers. How a program holds a number is outside Argentum.
- `name!` has the value null. It is a short way to write `name: null` with no children.
  A `name:` is different: its value is what is written below it.
- The same reading applies to a list item without a name, and to a plain item of a value list or of inline nodes.

## Quoted

| Escape | Meaning |
|---|---|
| `\\` | `\` |
| `\"` | `"` |
| `\n` | line break (LF) |
| `\t` | tab |
| `\u{1F600}` | the character with that Unicode code point; 1 to 6 hex digits |

- Any other `\` is an error. So is a code point that is not a Unicode scalar value.
- An unescaped `"` inside is an error.
- `""` is the empty string. It is not null.

Multi-line:

- A value that is only `"` opens it. A line that has one more tab than the node and then only `"` closes it.
- Every line in between is a value line: a line of the value. Nothing in between is a comment or a node.
- A value line has at least one more tab than the node. That many tabs are removed; the rest is the line.
- A blank line in between is an empty line of the value. It needs no tabs.
- The line breaks of the opening and closing lines are not part of the value. For an empty line at the start or end, put a blank line inside.
- The escapes apply on each line. A value line that is only `"` is written `\"`.
- For trailing whitespace, write `\u{20}` or `\t`.
- An item of a list opens it with `- "`. Its value lines are one tab deeper than the `-`.

## list

- A list item is `- ` followed by a value or by a named form: `name: value`, `name:`, or `name!`.
  What follows `- ` is the item itself, a node with or without a name.
- The `-` is followed by whitespace (a space or a tab), and all the whitespace after it is left out of the item.
  `- ` stands for that everywhere in this document.
- The lines one tab deeper than the `-` belong to the item, as they do to any node: they are the children of `- value`
  and of `- name: value`, and the value of `- name:`, which must have them. `- name!` cannot have any.
- Text that is not exactly a named form is a value: `- http://example.com`, `- 9:00`, `- done!x`, `- Hello world!`.
- To write a value that looks like a named form, quote it: `- "todo: buy milk"`.
- An item can be a value list or inline nodes: `- [a, b]`, `- {name: build, run: make}`.
  Such an item has no name, and the list or the nodes as its value.
- Named and unnamed items can be mixed in one list.
- Something must follow `- `. A line with only `-` is an error.
- Any other line that starts with `-` is read like every other line: `-x: 1` has the name `-x`, and `-red` is an error.
- `- ` cannot be followed by another `-` item: `- - a` and `- -` are errors. Write the value as `- "- a"`.
  For a list inside a list, use a value list (`- [a, b]`) or put a list under the item.

## value list

A list written on one line. Its items are values, value lists, and inline nodes:
a plain item is never read as a named form (`[color: blue]` has the value `color: blue`).
Each item is one of:

| Item starts with | Read as |
|---|---|
| `"` | quoted, up to the closing `"` |
| `[` | another value list, up to the matching `]` |
| `{` | inline nodes, up to the matching `}` |
| anything else | plain, up to the next `,` or the closing `]` |

- A plain item has leading and trailing whitespace removed. Whitespace in the middle stays.
- A plain item cannot contain `,`, `[`, `]`, `{`, or `}`.
- Only `,` or the closing `]` may follow a quoted item, a value list, or inline nodes.
- An empty item is an error (`[a, , b]`, `[a, b,]`). Write the empty string as `""`.
- `[]` is a list with zero items.
- Value lists and inline nodes can be inside one another at most 128 deep together, counting the outermost `[` or `{` as 1.
- A value list is the value of its node. `tags: [a, b]` has the same value as a `tags:` with `- a` and `- b` below it.
- The node can have children below it, like any node with a value.

## inline nodes

Named nodes written on one line, as a value. These two have the same value:

```
pos: {x: 1, y: 2}
```

```
pos:
	x: 1
	y: 2
```

- The items are separated by `,`. Each item is `name: value` or `name!`.
- A name is written as on a line, plain or quoted. A plain name here cannot contain `,`, `[`, `]`, `{`, or `}`.
- `:` is followed by whitespace, and a value must follow it. For an item without a value, write `name!`.
- A value is one of:

| Value starts with | Read as |
|---|---|
| `"` | quoted, up to the closing `"` |
| `[` | a value list, up to the matching `]` |
| `{` | other inline nodes, up to the matching `}` |
| anything else | plain, up to the next `,` or the closing `}` |

- A plain value follows the rules of a plain item of a value list.
- Only `,` or the closing `}` may follow a quoted value, a value list, or inline nodes.
- An empty item is an error (`{a: 1, , b: 2}`, `{a: 1,}`).
- `{}` is zero nodes.
- The same name can appear more than once.
- Inline nodes are the value of their node. The node can have children below it, like any node with a value.
- A node inside inline nodes has no children.

## Data model

A file is a sequence of blocks. A block is a sequence of named nodes or a list (a sequence of list items),
and two neighbouring blocks are never the same kind. An empty file has zero blocks.

A node has:

- a name (a list item may have none)
- a value: a string, a number, a boolean, null, a list, or a sequence of named nodes
- children: none, a sequence of named nodes, or a list

A list or a sequence of named nodes is the same value whether it is written on the line,
as a value list or inline nodes, or below a `name:`.
Only a node whose value is written on its line can have children.

## Errors

| Code | Error | Example |
|---|---|---|
| `bad-char` | A character that cannot be written directly | control characters, CR without LF |
| `space` | A space in the indentation | depth written with spaces; a line under `text: line 1` aligned with spaces |
| `too-deep` | Too deep | two or more tabs deeper than the previous node; tabs on the first line |
| `too-nested` | Nested beyond the limit | a node with 129 tabs; a value list 129 deep |
| `not-a-node` | Not a node | `a b: 1`; `{a: 1}` as a line; neither `:` nor `!` after the name; `{a, b: 1}`; `{a: }` |
| `no-space` | No whitespace after `:` or `-` | `name:value`, `-red` |
| `no-children` | `name:` with nothing below it | a line ending with `title:` |
| `after-bang` | Text or children after `name!` | `closed! x` |
| `empty-item` | Nothing in a list item | a line with only `-` |
| `item-in-item` | A list item directly inside a list item | `- - a`, `- -` |
| `mixed` | List items and lines without `- ` mixed under one node | `name: blue` next to `- red` under `tags:` |
| `unclosed-quote` | Unclosed quote | `"abc\"`; a multi-line value followed by a line with too few tabs, or by the end of the file, before the closing `"` |
| `bare-quote` | Unescaped `"` inside quotes | `"yes" and "no"` |
| `bad-escape` | Unknown escape, or a code point that is not a Unicode scalar value | `"C:\Users"`, `"\u{110000}"` |
| `list-empty-item` | Empty item in a value list or in inline nodes | `[a, , b]`, `[a, b,]`, `{a: 1,}` |
| `list-bracket` | Unquoted `[`, `]`, `{`, or `}` in a plain item | `[todo] later [done]`, `{a: x{y}` |
| `list-junk` | Text after a quoted item, a value list, or inline nodes | `["a" b]`, `[[1] 2]`, `{a: "x" y}` |

An error has a line number and a code.
An unclosed multi-line value is reported on the line that has too few tabs,
or on the line of its node when the file ends first.
