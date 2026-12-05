# Argentum Specification

A supplement to the [README](README.md). What the README already says is not repeated here.

## Principles

- **A line is an object.** An object has a value, and a name or none. After `- `, it can be written without a name.
- **One shape.** A document is objects, and so is everything inside it. `- ` writes an object that has no name.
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
| list object | an object written after `- ` |
| nested | a line is nested in the last line before it that has one tab fewer |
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
3. `#` follows the tabs: a comment.
4. `- ` follows the tabs: a list object, which is an object written after `- `.
5. Anything else: an object, written as `name: value`, `name:`, or `name!`.

Blank lines are skipped. A comment may have any number of tabs.

## Objects

| Form | Value | Children |
|---|---|---|
| `name: value` | what is written on the line | optional |
| `name:` | the lines nested in it; there must be some | none |
| `name!` | null | none |

- A line may have at most one more tab than the previous line. The first line has zero.
- A line has at most 128 tabs. The lines of a multi-line value are not counted.
- `:` is followed by whitespace (a space or a tab) or the end of the line.
  All the whitespace after it is left out of the value: `name:    value`.
- If nothing is left after removing whitespace, the line is the same as `name:`.
- The lines one tab deeper than a line are nested in it. Nested in `name: value` they are its children,
  and nested in `name:` they are its value.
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

- A value that is only `"` opens it. A line that has one more tab than the line that opened it, and then only `"`, closes it.
- Every line in between is a value line: a line of the value. Nothing in between is a comment or an object.
- A value line has at least one more tab than the line that opened it. That many tabs are removed; the rest is the line.
- A blank line in between is an empty line of the value. It needs no tabs.
- The line breaks of the opening and closing lines are not part of the value. For an empty line at the start or end, put a blank line inside.
- The escapes apply on each line. A value line that is only `"` is written `\"`.
- For trailing whitespace, write `\u{20}` or `\t`.
- An object without a name opens it with `- "`. Its value lines are one tab deeper than the `-`.

## List objects

- A list object is `- ` followed by `name: value`, `name:`, `name!`, or a value.
  A value after `- ` is an object without a name.
- The `-` is followed by whitespace (a space or a tab), and all the whitespace after it is left out.
  `- ` stands for that everywhere in this specification.
- The lines one tab deeper than the `-` are nested in the list object, as in any line: they are the children of `- value`
  and of `- name: value`, and the value of `- name:`, which must have them. `- name!` cannot have any.
- Anything else after `- ` is a value: `- http://example.com`, `- 9:00`, `- done!x`, `- Hello world!`.
- To write a value that looks like `name: value`, quote it: `- "todo: buy milk"`.
- The value can be an inline list or inline objects: `- [a, b]`, `- {name: build, run: make}`.
- Objects with a name and objects without one can follow each other.
- The `- ` is how a value without a name is written. Before a name it changes nothing:
  `- name: value` is the same object as `name: value`.
- Something must follow `- `. A line with only `-` is an error.
- Any other line that starts with `-` is read like every other line: `-x: 1` has the name `-x`, and `-red` is an error.
- Only the first `- ` of a line makes a list object. What follows it is read once, with a name or as a value:
  `- - a` has the value `- a`, and `- -` the value `-`.
  To put objects in an object without a name, use an inline list (`- [a, b]`) or nest them in it.

## Inline list

List objects written on one line, as a value. These two have the same value:

```
tags: [a, b, name: c]
```

```
tags:
	- a
	- b
	- name: c
```

- The list objects are separated by `,`. Each one is read as what follows `- ` on a line:
  `name: value`, `name!`, or a value.
- Anything else is a value: `[http://example.com, 9:00, done!x, Hello world!]`.
- To write a value that looks like `name: value`, quote it: `["todo: buy milk"]`.
- A `- ` is not written inside: `[- a]` has the value `- a`.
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
- An empty list object is an error (`[a, , b]`, `[a, b,]`). Write the empty string as `""`.
- `[]` is zero list objects.
- Inline lists and inline objects can be inside one another at most 128 deep together, counting the outermost `[` or `{` as 1.
- A list object here has no children.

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

- The lines in the brackets are one tab deeper than the line that opened them.
  A line that deep with only `]` after `[`, or only `}` after `{`, closes them.
- They mean what they mean on one line. Inside `{`, each line is an object with a name.
  Inside `[`, each line is a list object, read as what follows `- ` on a line: the `- ` is not written,
  and a line `- a` has the value `- a`.
- The lines are read like any other lines. A value goes to the end of its line, lines can be nested in a line,
  and blank lines and comments are skipped. There are no `,`.
- After the closing bracket, the lines one tab deeper than the line that opened the brackets are its children:

```
item: {
	kind: fruit
	}
	count: 3
```

- An object without a name opens them with `- [` or `- {`. The lines in them are one tab deeper than the `-`.
- Brackets that are not closed are an error: a line with fewer tabs comes, or the text ends, before the closing bracket.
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
Neither is the `- ` before a name: `- name: a` and `name: a` are the same object, and `[x: 1]` is the same as `{x: 1}`.

The lines nested in `name: value` are its children. The lines nested in `name:` are its value, and it has no children.

## Errors

| Code | Error | Example |
|---|---|---|
| `after-bang` | Text after `name!` on its line | `closed! x` |
| `bad-char` | A character that cannot be written directly | control characters, CR without LF, U+FEFF after the first character |
| `empty-list-object` | Nothing in a list object | a line with only `-` |
| `indent-deep` | Indented too deep | two or more tabs deeper than the previous line; tabs on the first line |
| `indent-limit` | More tabs than a line can have | a line with 129 tabs |
| `indent-space` | A space in the indentation | depth written with spaces; a line under `text: line 1` aligned with spaces |
| `inline-bracket` | Unquoted `[`, `]`, `{`, or `}` in a plain value or a plain name inside brackets; brackets that are not closed | `[todo] later [done]`, `{a: x{y}`; a line ending with `tags: [` and no line of only `]` |
| `inline-empty` | An empty list object in an inline list, or an empty object in inline objects | `[a, , b]`, `[a, b,]`, `{a: 1,}` |
| `inline-junk` | Text after a quoted value, an inline list, or inline objects | `["a" b]`, `[[1] 2]`, `{a: "x" y}` |
| `inline-limit` | Brackets nested deeper than they can be | an inline list 129 deep |
| `nested-after-bang` | Lines nested in `name!` | a line one tab deeper than `closed!` |
| `nested-none` | `name:` with nothing nested in it | a line ending with `title:` |
| `no-space` | No whitespace after `:` or `-` | `name:value`, `-red` |
| `not-an-object` | Not an object | `a b: 1`; `{a: 1}` as a line; neither `:` nor `!` after the name; `{a, b: 1}`; `{- a}`; `{a: }`; `[a: ]` |
| `quote-bare` | Unescaped `"` inside quotes | `"yes" and "no"` |
| `quote-escape` | Unknown escape, or a code point that is not a Unicode scalar value | `"C:\Users"`, `"\u{110000}"` |
| `quote-unclosed` | Unclosed quote | `"abc\"`; a multi-line value followed by a line with too few tabs, or by the end of the text, before the closing `"` |

An error has a line number and a code.
An unclosed multi-line value is reported on the line that has too few tabs,
or on the line that opened it when the text ends first.
