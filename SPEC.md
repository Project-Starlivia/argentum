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

1. Empty or whitespace only: a blank line.
2. The previous node has something on its first line, its value has not ended,
   the line has the same number of tabs, and a space follows the tabs: a value line.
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
| One line, starts with `"` and ends with `"` | quoted |
| One line, starts with `[` and ends with `]` | value list |
| One line, only `"` | error |
| Has value lines, and the first line is only `"` | multi-line quoted |
| Anything else | plain |

A value that merely starts with `"` or `[` is plain.

```
link: [text](https://example.com)
say: "yes" he said
```

To write a string whose whole shape is `"…"` or `[…]`, quote it (`"[todo]"`).

## Value lines

- A blank line between value lines is part of the value (an empty line). Blank lines after the last value line are dropped.
- Value lines are contiguous. Only blank lines may come between them. A node or a comment ends them.
- Only a node with something on its first line can have value lines.
- A value with value lines is not interpreted (except multi-line quoted).
  It is plain even if a line looks like `name: value` or starts with `#`, `"`, or `[`.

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

- A first line that is only `"` opens it. The last value line must be only `"`.
- The line breaks of the opening and closing lines are not part of the value. For an empty line at the start or end, put a blank line inside.
- For trailing whitespace, write `\u{20}` or `\t`.

## list

- Something must follow `- `. A line with only `-`, or `-red`, is an error.
- An item is a node without a name. It can have value lines and children, like `name: value`.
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

| Error | Example |
|---|---|
| Invalid UTF-8, or a character that cannot be written directly | control characters, CR without LF |
| A line that is not a value line starts with a space | depth written with spaces; a line starting with a space after a node without a value, a child, or a comment |
| Too few spaces on a value line | fewer than 6 spaces on the line after `item: apple` |
| Too deep | two or more tabs deeper than the previous node; tabs on the first line |
| Not a node | a character not allowed in a name; neither `:` nor `!` |
| No space after `:` or `-` | `name:value`, `-red` |
| `name:` without children | a line ending with `title:` |
| Text or children after `name!` | `closed! x` |
| Nothing in a list item | a line with only `-`; `-!` |
| Named nodes and list items mixed | `name: blue` next to `- red` |
| Unclosed quote | a value that is only `"`; `"abc\"`; multi-line whose last line is not only `"` |
| Unescaped `"` inside quotes | `"yes" and "no"` |
| Unknown escape, or a code point that is not a Unicode scalar value | `"C:\Users"`, `"\u{110000}"` |
| Empty item in a value list | `[a, , b]`, `[a, b,]` |
| Unquoted `[` or `]` in a value list item | `[todo] later [done]` |
| Text after a quoted item or a nested list | `["a" b]`, `[[1] 2]` |
| Children after a value list | a line one tab deeper than `tags: [a]` |
