# Argentum Specification

A supplement to the [README](README.md). What the README already says is not repeated here.

## Principles

- **One kind of node.** Every node has a name, a value, and children. There are no types; a value is always a string.
- **What you see is the value.** Invisible things (trailing whitespace, the kind of line break) carry no meaning.
  To put something invisible in a value, quote it and write it in a visible form.
- **Meaning belongs to the application.** Which names are allowed and how values are read is decided outside Argentum.
- **Invalid input is always an error.** A parser never guesses.

## File

- The encoding is UTF-8. A leading BOM is ignored.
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
- `:` is followed by a space or the end of the line.
- If nothing is left after removing whitespace, the line is the same as `name:`.
- Children are the lines one tab deeper. They are either all named nodes or all list items.
  The top level (zero tabs) follows the same rule.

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

- Something must follow `- `. A line with only `-`, or `-red`, is an error.
- An item is a node without a name. It can have a multi-line value and children, like `name: value`.
- To give items names, do not use a list; repeat nodes with the same name.

## value list

It produces the same tree as a list written on separate lines. Each item is one of:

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
- A node written with a value list has no value and has the list as its children. It cannot have other children.

## Data model

An ordered tree. A node has:

- a name (list items have none)
- a value, if any; a string
- children: none, a sequence of named nodes, or a list
- a line number

## Errors

| Code | Error | Example |
|---|---|---|
| `bad-utf8` | Invalid UTF-8 | a byte sequence that is not UTF-8 |
| `bad-char` | A character that cannot be written directly | control characters, CR without LF |
| `space` | A space in the indentation | depth written with spaces; a line under `text: line 1` aligned with spaces |
| `too-deep` | Too deep | two or more tabs deeper than the previous node; tabs on the first line |
| `not-a-node` | Not a node | a character not allowed in a name; neither `:` nor `!` |
| `no-space` | No space after `:` or `-` | `name:value`, `-red` |
| `no-children` | `name:` without children | a line ending with `title:` |
| `after-bang` | Text or children after `name!` | `closed! x` |
| `empty-item` | Nothing in a list item | a line with only `-`; `-!` |
| `mixed` | Named nodes and list items mixed | `name: blue` next to `- red` |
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
