# Argentum Specification

A supplement to the [README](README.md). What the README already says is not repeated here.

## Principles

- **A line is an object.** An object has a value, and a name or none. `- ` writes an object that has no name,
  and what follows the `- ` is its value.
- **One shape.** A document is objects, and so is everything inside it.
- **Few types, read narrowly.** A value is a string unless it is exactly `true`, `false`, `null`, `inf`, `-inf`, `nan`, or a number.
- **What you see is the value.** Invisible things (trailing whitespace, the kind of line break) carry no meaning.
  To put something invisible in a value, quote it and write it in a visible form.
- **Meaning belongs to the application.** Which names are allowed and what a value means is decided outside Argentum.
- **Invalid input is always an error.** A parser never guesses.

## Words

| Word | Meaning |
|---|---|
| file | a `.ag` file: bytes, in UTF-8 |
| text | the characters of a file, in lines. It is what a parser reads and what a writer gives |
| document | what a text says: its objects, in order |
| object | a value, with a name or without one, and with children or without |
| name | the name of an object: a string |
| value | the value of an object: a string, a number, a boolean, null, or objects |
| children | the objects nested in a line that has its value on it |
| list object | the object without a name that `- ` writes |
| indentation | the whitespace a line starts with |
| column | where something is on a line, counted from 0. A space is one column; a tab goes to the next column that is a multiple of 2 |
| place | the column where an object is written: the column of its line, or where it starts after `- `. For a list object, the column of its `-` |
| nested | an object that is written deeper than the place of the object before it is nested in that object |
| plain, quoted | written as it is; written between `"` |
| inline list, inline objects | objects written on one line, in `[…]`; in `{…}`, where each has a name |
| brackets | `[` and `]`, `{` and `}` |
| whitespace | space and tab |

Each of these is one thing, and has this one word.

## File and text

- A `.ag` file holds one document. The file is UTF-8. Bytes that are not UTF-8 are rejected, never replaced with other characters.
- Turning the bytes of a file into its text is outside Argentum. Everything after this is about the text.
- A U+FEFF (BOM) as the first character is ignored.
- Line breaks are LF or CRLF. A line break inside a value is always LF. The final line break is optional.
- Whitespace is space and tab. Trailing whitespace is ignored on every line.
- These cannot be written directly. Write them as `\u{…}` inside quotes.
  - Control characters other than tab and line breaks: U+0000 to U+001F, and U+007F to U+009F.
  - A CR without LF.
  - U+FEFF anywhere but as the first character.
  - U+FFFE and U+FFFF, which are not characters.
- A text that is empty, or has only comments, is valid. Its document has zero objects.

## Classifying lines

Lines are classified top to bottom, in this order. The "previous line" is the last line before it that is an object.

1. A multi-line quoted value is open: a value line, or the line that closes it.
2. Empty or whitespace only: a blank line.
3. `#` follows the indentation: a comment.
4. `- ` follows the indentation: a list object.
5. Anything else: an object, written as `name: value`, `name:`, or `name!`.

Blank lines are skipped. A comment may be indented in any way.

## Indentation

A line is indented with spaces, with tabs, or with both. How deep a line is, is its column.

- The first object of a text may be indented.
- Every later line is compared with the object of the previous line.
  Where that line has `- ` before an object, it is the object after the last `- `.
  - Deeper than the place of that object, the line is nested in it. One column is enough.
  - At its place, the line follows it.
  - Shallower, the line follows one of the objects that object is nested in: the one whose place is the column of the line.
    If none of them has that place, the line is an error.
- So the lines nested in an object are at one column, the column of the first of them. So are the objects of a text.
- Blank lines and comments have no column: no line is compared with them.
- Objects are nested at most 128 deep. The lines in brackets over lines count as nested in the object that opened them.
  The lines of a multi-line value are not counted.

```
a: 1
b: 2
 c: 3
d: 4
```

`c` is nested in `b`: one column is enough.

```
a:
  x: 1
 c: 3
```

The third line is an error: it is shallower than `x`, and the place of `a` is not column 1.

- A tab at the start of a line is two columns. Two spaces more for the lines nested in an object is what a writer gives.
- With tabs shown two columns wide, the nesting of a text looks as it is read.
  A text of tabs only, or of spaces only, shows its nesting rightly at any width.

## Objects

| Form | Value | Children |
|---|---|---|
| `name: value` | what is written on the line | optional |
| `name:` | the lines nested in it; there must be some | none |
| `name!` | null | none |

- `:` is followed by whitespace (a space or a tab) or the end of the line.
  All the whitespace after it is left out of the value: `name:    value`.
- If nothing is left after removing whitespace, the line is the same as `name:`.
- The lines nested in `name: value` are its children, and the lines nested in `name:` are its value.
  Nothing can be nested in `name!`.
- Lines with `- ` and lines without it can follow each other anywhere: at the top level, and nested in a line.
  Blank lines and comments change nothing.

## Names

- A plain name is one or more characters with no whitespace among them. Symbols are ordinary characters:
  `title`, `Title`, `2024`, `名前`, `runs-on`, `depends_on`, `$ref`, `a.b`, `-x`.
- A plain name does not start with `"`, `[`, or `{`.
  A line that starts with `#` is a comment, and a line that starts with `- ` is a list object, before any name is read.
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
| Starts with `[` and ends with `]` | an inline list |
| Starts with `{` and ends with `}` | inline objects |
| Only `"` | multi-line quoted; the lines that follow belong to it |
| Only `[` or only `{` | brackets over lines; the lines that follow are in them |
| Anything else | plain |

A value that merely starts with `"`, `[`, or `{` is plain. No symbol is special at the start of a value.
An inline list and inline objects are values like any other: the line can have children.

```
link: [text](https://example.com)
say: "yes" he said
note: **important**
glob: *.txt
```

To write a string whose whole shape is `"…"`, `[…]`, or `{…}`, quote it (`"[todo]"`, `"{{ name }}"`).
So is a string that is only `[` or only `{`.

## Types

A value that is not objects is a string, a number, a boolean, or null.
A quoted value is always a string. A plain value is read by its whole text:

| Plain value | Read as |
|---|---|
| `true`, `false` | a boolean |
| `null` | null |
| a number | a number |
| `inf`, `-inf` | a number: an infinity |
| `nan` | a number: the value that is not a number |
| anything else | a string |

- A number has the form of a JSON number: an optional `-`, then `0` or digits that do not start with `0`,
  then an optional fraction (`.` and digits), then an optional exponent (`e` or `E`, an optional sign, and digits).
  `0`, `-1`, `1.5`, `1e3`, `-0.5E-2`.
- `inf`, `-inf` and `nan` are the values of floating point that have no digits: the two infinities, and the value that is not a number.
  They are written exactly so.
- Nothing else is a number, a boolean, or null. These are strings:
  `True`, `yes`, `NO`, `~`, `010`, `+1`, `.5`, `1.`, `0x10`, `1_000`, `12:30`, `2026-12-02`, `1.2.3`, `NaN`, `Inf`, `+inf`, `-nan`, `Infinity`.
- To write one of them as a string, quote it: `"true"`, `"null"`, `"1"`, `"inf"`.
- Argentum says which values are numbers. How a program holds a number is outside Argentum.
- `name!` has the value null. It is a short way to write `name: null` with no children.
  A `name:` is different: its value is what is nested in it.
- The same reading applies to a value after `- `, and to a plain value in an inline list or in inline objects.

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

- A value that is only `"` opens it. The first line after it that is whitespace and then only `"` closes it.
  The closing line may be at any column.
- Every line in between is a value line: a line of the value. Nothing in between is a comment or an object,
  and the column of a line in between says nothing.
- A value line starts with the same whitespace as the closing line, character for character.
  That whitespace is removed; the rest is the line. A tab and two spaces are not the same here.
- A blank line in between is an empty line of the value. It needs no whitespace.
- The line breaks of the opening and closing lines are not part of the value. For an empty line at the start or end, put a blank line inside.
- The escapes apply on each line. A value line that is only `"` is written `\"`.
- For trailing whitespace, write `\u{20}` or `\t`.
- The children of the object come after the closing line. Their column need not be that of the closing line.
- An object without a name opens it with `- "`.

```
text: "
    line 1
  line 2
  "
```

The closing line has two spaces. The value is `  line 1` and `line 2`.

```
text: "
  line 1
"
```

The closing line has no whitespace, so nothing is removed. The value is `  line 1`.

## List objects

- A list object is an object without a name. It is written `- `, followed by a value,
  by an object (`name: value`, `name:`, `name!`), or by another list object.
- The `-` is followed by whitespace (a space or a tab), and all the whitespace after it is left out.
  `- ` stands for that everywhere in this specification.
- `- value` has that value. The lines deeper than its `-` are nested in it: they are its children.
- An object after `- `, or another list object after it, is nested in the list object.
  The value of the list object is that object, and the lines that follow it at its place.

```
steps:
  - name: build
    run: make
      shell: bash
  - name: test
```

`steps` has two list objects. The value of the first is `name` and `run`, and `shell` is a child of `run`.
It is the same as `- {name: build, run: make}` with `shell` nested in `run`.

- The object after `- ` has its place where it is written, whatever the whitespace after the `-`:
  `-   name: build` puts `name` at column 4, and `run` follows it at column 4.
- What is nested in that object is deeper than its place, as in any line:
  the children of `name: value`, and the value of `name:`.

```
- size: large
    unit: cm
  color: red
```

`unit` is a child of `size`; `color` follows `size` in the same value.

- A line between the column of the `-` and the place of that object is an error.
- `- - a` is a list in a list. The second `-` has its place at its column, and the lines at that column follow it:

```
- - a
  - b
- - c
```

is `[[a, b], [c]]`.

- A list object written this way has no children. For one with a value of objects and children, use brackets:
  `- {name: build}` with lines nested in it.
- Anything else after `- ` is a value: `- http://example.com`, `- 9:00`, `- done!x`, `- Hello world!`.
- To write a value that looks like `name: value`, quote it: `- "todo: buy milk"`.
  So is a value that starts with `- `: `- "- a"`.
- The value can be an inline list or inline objects: `- [a, b]`, `- {name: build, run: make}`.
- Objects with a name and list objects can follow each other at one place.
  An object with a name is written without `- `: with it, it would be inside a list object.
- Something must follow `- `. A `-` with nothing after it is an error, wherever it is: a line with only `-`, and `- -`.
- Any other line that starts with `-` is read like every other line: `-x: 1` has the name `-x`, and `-red` is an error.

## Inline list

Objects written on one line, as a value: with a name or without one. These two have the same value:

```
tags: [a, b, name: c]
```

```
tags:
  - a
  - b
  name: c
```

- The objects are separated by `,`. Each one is `name: value`, `name!`, or a value.
  A value is an object without a name, as after `- ` on a line.
- Anything else is a value: `[http://example.com, 9:00, done!x, Hello world!]`.
- To write a value that looks like `name: value`, quote it: `["todo: buy milk"]`.
- A `- ` is not written inside, and is text there: `[- a]` has the value `- a`.
  A list in a list is `[[a]]`, and an object without a name that holds `name: c` is `[{name: c}]`.
- A value is one of:

| Value starts with | Read as |
|---|---|
| `"` | quoted, up to the closing `"` |
| `[` | another inline list, up to the matching `]` |
| `{` | inline objects, up to the matching `}` |
| anything else | plain, up to the next `,` or the closing `]` |

- A plain value has leading and trailing whitespace removed. Whitespace in the middle stays.
- A plain value cannot contain `,`, `[`, `]`, `{`, or `}`. Neither can a plain name here.
- Only `,` or the closing `]` may follow a quoted value, an inline list, or inline objects.
- `:` is followed by whitespace, and a value must follow it. For an object without a value, write `name!`.
- An empty object is an error (`[a, , b]`, `[a, b,]`). Write the empty string as `""`.
- `[]` is zero objects.
- Inline lists and inline objects can be inside one another at most 128 deep together, counting the outermost `[` or `{` as 1.
- An object here has no children.

## Inline objects

Objects with a name, written on one line, as a value. These two have the same value:

```
pos: {x: 1, y: 2}
```

```
pos:
  x: 1
  y: 2
```

- The objects are separated by `,`. Each one is `name: value` or `name!`: it has a name.
  `{a, b}` and `{- a}` are errors.
- A name is written as on a line, plain or quoted. A plain name here cannot contain `,`, `[`, `]`, `{`, or `}`.
- `:` is followed by whitespace, and a value must follow it. For an object without a value, write `name!`.
- A value is one of:

| Value starts with | Read as |
|---|---|
| `"` | quoted, up to the closing `"` |
| `[` | an inline list, up to the matching `]` |
| `{` | other inline objects, up to the matching `}` |
| anything else | plain, up to the next `,` or the closing `}` |

- A plain value follows the rules of a plain value in an inline list.
- Only `,` or the closing `}` may follow a quoted value, an inline list, or inline objects.
- An empty object is an error (`{a: 1, , b: 2}`, `{a: 1,}`).
- `{}` is zero objects.
- The same name can appear more than once.
- An object here has no children.

## Brackets over lines

A value that is only `[` or only `{` opens brackets, and the lines that follow are what is in them.
These three have the same value:

```
pos: {x: 1, y: 2}
```

```
pos: {
  x: 1
  y: 2
  }
```

```
pos:
  x: 1
  y: 2
```

- The first line in the brackets may be at any column:
  deeper than the object that opened the brackets, at its place, or shallower.
- A line with only `]` after `[`, or only `}` after `{`, closes them. It may be at any column.
- The lines in the brackets are compared with each other only, and not with the objects outside.
  A line that is shallower than the first line in the brackets is an error.
- They mean what they mean on one line. Inside `{`, each line is an object with a name.
  Inside `[`, each line is `name: value`, `name:`, `name!`, or a value: the `- ` is not written,
  and a line `- a` has the value `- a`.
- The lines are read like any other lines. A value goes to the end of its line, lines can be nested in a line,
  and blank lines and comments are skipped. There are no `,`.
- The line after the closing bracket is compared with the object that opened the brackets.
  The lines deeper than its place are its children. Their column need not be that of the lines in the brackets.

```
item: {
  kind: fruit
}
  count: 3
```

- An object without a name opens them with `- [` or `- {`.
- Brackets that are not closed are an error: the text ends before the closing bracket.
  It is reported on the line that opened them.
- Inside `[`, a value that is only `]` is quoted: `"]"`. So is one that starts with `#`: a line that starts with `#` is a comment.

## Data model

A document is objects, in the order they are written.

An object has:

- a name, or none (`- a`)
- a value: a string, a number, a boolean, null, or objects
- children: none, or objects

How objects are written is not part of it: in brackets on one line, in brackets over lines, or nested.
`tags: [a, b]` and a `tags:` with `- a` and `- b` nested in it
are the same; so are `pos: {x: 1}` and a `pos:` with `x: 1` nested in it.
`[x: 1]` is the same as `{x: 1}`, and `- x: 1` is the same as `- {x: 1}`.

`- name: a` and `name: a` are not the same: the first is an object without a name, whose value holds `name`.

The lines nested in `name: value` are its children. The lines nested in `name:` are its value, and it has no children.

## Errors

| Code | Error | Example |
|---|---|---|
| `after-bang` | Text after `name!` on its line | `closed! x` |
| `bad-char` | A character that cannot be written directly | control characters, CR without LF, U+FEFF after the first character |
| `empty-list-object` | Nothing in a list object | a line with only `-`; `- -` |
| `indent-limit` | Objects nested deeper than they can be | a line nested 129 deep |
| `indent-unmatched` | A line at the place of no object it can follow | a line one column shallower than the lines before it, with no line above at that column |
| `inline-bracket` | Unquoted `[`, `]`, `{`, or `}` in a plain value or a plain name inside brackets; brackets that are not closed | `[todo] later [done]`, `{a: x{y}`; a line ending with `tags: [` and no line of only `]` |
| `inline-empty` | An empty object in an inline list or in inline objects | `[a, , b]`, `[a, b,]`, `{a: 1,}` |
| `inline-junk` | Text after a quoted value, an inline list, or inline objects | `["a" b]`, `[[1] 2]`, `{a: "x" y}` |
| `inline-limit` | Brackets nested deeper than they can be | an inline list 129 deep |
| `nested-after-bang` | Lines nested in `name!` | a line deeper than `closed!` |
| `nested-none` | `name:` with nothing nested in it | a line ending with `title:` |
| `no-space` | No whitespace after `:` or `-` | `name:value`, `-red` |
| `not-an-object` | Not an object | `a b: 1`; `{a: 1}` as a line; neither `:` nor `!` after the name; `{a, b: 1}`; `{- a}`; `{a: }`; `[a: ]` |
| `quote-bare` | Unescaped `"` inside quotes | `"yes" and "no"` |
| `quote-escape` | Unknown escape, or a code point that is not a Unicode scalar value | `"C:\Users"`, `"\u{110000}"` |
| `quote-indent` | A value line that does not start with the whitespace of the closing line | a closing line with four spaces after a value line with two |
| `quote-unclosed` | Unclosed quote | `"abc\"`; a multi-line value with no closing line before the end of the text |

An error has a line number and a code.
An unclosed multi-line value is reported on the line that opened it.
The errors of a multi-line value are found in this order: first that it is closed;
then its lines from top to bottom, and on each line its whitespace before its escapes.
