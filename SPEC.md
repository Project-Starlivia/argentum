# Argentum Specification

A supplement to the [README](README.md). What the README already says is not repeated here.

## Principles

- **One kind of node.** Every node has a name, a value, and children. There are no types; a value is always a string.
- **What you see is the value.** Invisible things (trailing whitespace, the kind of line break) carry no meaning.
  To put something invisible in a value, quote it and write it in a visible form.
- **Meaning belongs to the application.** Which names are allowed and how values are read is decided outside Argentum.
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
| `name: value` | yes | optional |
| `name:` | no | required |
| `name!` | no | none |

- A node may have at most one more tab than the previous node. The first line has zero.
- A node has at most 128 tabs. The lines of a multi-line value are not counted.
- `:` is followed by a space or the end of the line.
- If nothing is left after removing whitespace, the line is the same as `name:`.
- Children are the lines one tab deeper. Either every one of them is a list item (a line that starts with `- `), or none is.
- At the top level (zero tabs) the two kinds can alternate. Each run of list items is a list,
  and each run of other lines is a sequence of named nodes. Blank lines and comments do not split a run.

## Names

- A plain name is one or more ASCII letters, digits, and characters above ASCII (U+0080 and up):
  `title`, `Title`, `2024`, `名前`.
- Any other name is quoted: `"a-b": 1`, `"a b": 1`. It is written like a quoted value, with the same escapes,
  and `:` or `!` comes right after the closing `"`. The name is the text inside the quotes.
- A name is not empty: `"": 1` is an error.

## Reading a value

| Value | Read as |
|---|---|
| Starts with `"` and ends with `"` | quoted |
| Starts with `[` and ends with `]` | value list |
| Only `"` | multi-line quoted; the lines that follow belong to it |
| Anything else | plain |

A value that merely starts with `"` or `[` is plain.

```
link: [text](https://example.com)
say: "yes" he said
```

To write a string whose whole shape is `"…"` or `[…]`, quote it (`"[todo]"`).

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
- `""` is the empty string. It is not the same as having no value.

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
- The lines one tab deeper than the `-` are the children of the item. `- name:` must have them; `- name!` cannot.
- Text that is not exactly a named form is a value: `- http://example.com`, `- 9:00`, `- done!x`, `- a-b: 1`.
- To write a value that looks like a named form, quote it: `- "todo: buy milk"`.
- Named and unnamed items can be mixed in one list.
- Something must follow `- `. A line with only `-`, or `-red`, is an error.
- `- ` cannot be followed by another `-` item: `- - a` and `- -` are errors. Write the value as `- "- a"`.
  For a list inside a list, use a value list (`- [a, b]`) or put a list under the item.

## value list

A list written on one line. Its items are values and value lists only:
an item is never read as a named form (`[color: blue]` has the value `color: blue`), and it has no children.
Each item is one of:

| Item starts with | Read as |
|---|---|
| `"` | quoted, up to the closing `"` |
| `[` | a nested value list, up to the matching `]` |
| anything else | plain, up to the next `,` or the closing `]` |

- A plain item has leading and trailing whitespace removed. Whitespace in the middle stays.
- A plain item cannot contain `,`, `[`, or `]`.
- Only `,` or the closing `]` may follow a quoted item or a nested list.
- An empty item is an error (`[a, , b]`, `[a, b,]`). Write the empty string as `""`.
- `[]` is a list with zero items.
- Value lists nest at most 128 deep, counting the outermost `[` as 1.
- A node written with a value list has no value and has the list as its children. It cannot have other children.

## Data model

A file is a sequence of blocks. A block is a sequence of named nodes or a list,
and two neighbouring blocks are never the same kind. An empty file has zero blocks.

A node has:

- a name (a list item may have none)
- a value, if any; a string
- children: none, a sequence of named nodes, or a list (a sequence of list items)
- a line number

## Errors

| Code | Error | Example |
|---|---|---|
| `bad-char` | A character that cannot be written directly | control characters, CR without LF |
| `space` | A space in the indentation | depth written with spaces; a line under `text: line 1` aligned with spaces |
| `too-deep` | Too deep | two or more tabs deeper than the previous node; tabs on the first line |
| `too-nested` | Nested beyond the limit | a node with 129 tabs; a value list 129 deep |
| `not-a-node` | Not a node | `a-b: 1`; an empty name; neither `:` nor `!` after the name |
| `no-space` | No space after `:` or `-` | `name:value`, `-red` |
| `no-children` | `name:` without children | a line ending with `title:` |
| `after-bang` | Text or children after `name!` | `closed! x` |
| `empty-item` | Nothing in a list item | a line with only `-`; `-!` |
| `item-in-item` | A list item directly inside a list item | `- - a`, `- -` |
| `mixed` | List items and lines without `- ` mixed under one node | `name: blue` next to `- red` under `tags:` |
| `unclosed-quote` | Unclosed quote | `"abc\"`; a multi-line value followed by a line with too few tabs, or by the end of the file, before the closing `"` |
| `bare-quote` | Unescaped `"` inside quotes | `"yes" and "no"` |
| `bad-escape` | Unknown escape, or a code point that is not a Unicode scalar value | `"C:\Users"`, `"\u{110000}"` |
| `list-empty-item` | Empty item in a value list | `[a, , b]`, `[a, b,]` |
| `list-bracket` | Unquoted `[` or `]` in a value list item | `[todo] later [done]` |
| `list-junk` | Text after a quoted item or a nested list | `["a" b]`, `[[1] 2]` |
| `child-of-list` | Children after a value list | a line one tab deeper than `tags: [a]` |

An error has a line number and a code.
An unclosed multi-line value is reported on the line that has too few tabs,
or on the line of its node when the file ends first.
